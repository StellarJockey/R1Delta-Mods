const THROW_POWER = 620
const ATTACH_SFX = "Weapon_ProximityMine_Land"
const COVER_SHIELD_HEALTH = 32000

function ProximityMinePrecache()
{
	if ( WeaponIsPrecached( self ) )
		return

	PrecacheParticleSystem( "wpn_laser_blink" )

	if ( IsServer() )
	{
		PrecacheEntity( "npc_grenade_frag" )
	}
}
ProximityMinePrecache()

function OnWeaponActivate( activateParams )
{
}

function OnWeaponDeactivate( deactivateParams )
{
}

function OnWeaponTossReleaseAnimEvent( attackParams )
{
	local player = self.GetWeaponOwner()

	if ( IsClient() && !self.ShouldPredictProjectiles() )
		return


	local attackPos
	if ( IsValid( player ) )
		attackPos = GetProximityMineThrowStartPos( player, attackParams.pos )
	else
		attackPos = attackParams.pos

	local velocity = GetProximityMineThrowVelocity( player, attackParams.dir.GetAngles() )
	local angularVelocity = Vector( 600, RandomFloat( -300, 300 ), 0 )

	local fuseTime = 0	// infinite

	local proximityMine = self.FireWeaponGrenade( attackPos, velocity, angularVelocity, fuseTime, damageTypes.Explosive, damageTypes.Explosive, PROJECTILE_PREDICTED, true, true )

	if ( proximityMine )
	{
		if ( IsServer() )
		{
			EmitSoundOnEntityExceptToPlayer( player, player, "weapon_proximitymine_throw" )
			Grenade_Init( proximityMine, self )
				
			thread ManageDeployableCoverCooldown( self, player, proximityMine )
		}
	}
	return 1
}

function GetProximityMineThrowStartPos( player, baseStartPos )
{
	return player.OffsetPositionFromView( baseStartPos, Vector( 15.0, 0.0, 0.0 ) )	// forward, right, up
}

function GetProximityMineThrowVelocity( player, baseAngles )
{
	baseAngles += Vector( -10, 0, 0 )
	return baseAngles.AnglesToForward() * THROW_POWER
}

function OnProjectileCollision( collisionParams )
{
	local bounceDot = 1.0  // sets the dot of the normals it'll stick to
	PlantStickyEntity( self, collisionParams, bounceDot, Vector( 90, 0, 0 ), false, Vector( 0, 0, -3.9 ) )

	if ( IsServer() )
	{
		local player = self.GetOwner()

		if ( !IsValid( player ) )
		{
			self.Kill()
			return
		}

		EmitSoundOnEntity( self, ATTACH_SFX )

		// Spawn one shield per projectile, however many times it bounces
		if ( !( "shieldStarted" in self.s ) )
		{
			self.s.shieldStarted <- true
			local duration = self.GetWeaponInfoFileKeyField( "fire_duration" )
			thread ProximityMineSpawnShield( self, duration )
		}
	}
}

function ManageDeployableCoverCooldown( weapon, player, mine )
{
    weapon.EndSignal( "OnDestroy" )

    WaitEndFrame()
    weapon.SetNextAttackAllowedTime( Time() + 999 )   // in flight: bar stays full

    local cooldown = PlayerHasPassive( player, PAS_POWER_CELL ) ? 16.67 : 25.0
    local duration = weapon.GetWeaponInfoFileKeyField( "fire_duration" ).tofloat()
    local active = false

    while ( IsValid( mine ) )
    {
        if ( !active && "shieldActive" in mine.s )
        {
            active = true
            weapon.SetNextAttackAllowedTime( Time() + duration + cooldown )
        }
        wait 0.1
    }

    // Shield expired, broke, or the projectile was destroyed
    weapon.SetNextAttackAllowedTime( Time() + cooldown )
    wait cooldown

    weapon.SetWeaponPrimaryClipCount( 1 )
}

function ProximityMineSpawnShield( mine, lifetime )
{
	Assert( IsServer() )

	// Wait until it sticks or stops moving, without relying on catching the "Planted" signal
	local timeout = Time() + 1.5
	while ( IsValid( mine ) && !mine.s.planted && mine.GetVelocity().Length() > 1 && Time() < timeout )
		wait 0.05
		
		
	Wait( 0.35 )

	// Abort if invalid or owner died
	if ( !IsValid( mine ) )
		return

	local owner = mine.GetOwner()
	if ( !IsValid( owner ) || (owner.IsPlayer() && !IsAlive( owner )) )
	{
		if ( IsValid( owner ) && owner.IsPlayer() )
			CleanupPlayerProximityMine( owner, mine )
		else
			mine.Kill()
		return
	}

	local origin = mine.GetOrigin()
	local angles = mine.GetAngles()
	local radius = MINION_BUBBLE_SHIELD_RADIUS // 230

	local vortexSphere = CreateEntity( "vortex_sphere" )
	vortexSphere.kv.spawnflags = 1 | 2    // | 8 // SF_ABSORB_BULLETS | SF_BLOCK_OWNER_WEAPON | SF_ABSORB_CYLINDER
	vortexSphere.kv.enabled = 0
	vortexSphere.kv.radius = radius
	vortexSphere.SetAngles( angles )
	vortexSphere.SetOrigin( origin )

	local blocker = CreateEntity( "prop_dynamic" )
	blocker.kv.model = "models/fx/xo_shield.mdl"
	blocker.kv.solid = 6 // use VPhysics
	blocker.kv.CollisionGroup = 21 // COLLISION_GROUP_BLOCK_WEAPONS: blocks bullets/projectiles, not players or AI
	blocker.SetOrigin( origin )
	blocker.SetAngles( angles )
	blocker.SetBossPlayer( owner )

	DispatchSpawn( blocker )
	
	blocker.Hide()
	vortexSphere.SetMaxHealth( COVER_SHIELD_HEALTH )
	vortexSphere.SetHealth( COVER_SHIELD_HEALTH )
	DispatchSpawn( vortexSphere, true )
	EmitSoundOnEntity( mine, "ShieldWall_Deploy" )
	vortexSphere.Fire( "Enable" )
	mine.s.shieldActive <- true

	// Create particle FX
	local fxname = FX_SPECTRE_BUBBLESHIELD
	local particleSystem = CreateEntity( "info_particle_system" )
	particleSystem.kv.start_active = 1
	particleSystem.kv.VisibilityFlags = 7
	particleSystem.kv.effect_name = fxname
	particleSystem.SetName( UniqueString() )
	particleSystem.SetOrigin( origin )
	DispatchSpawn( particleSystem, false )

	EmitSoundOnEntity( vortexSphere, "BubbleShield_Sustain_Loop" )

	// Centralized cleanup on thread end
	OnThreadEnd(
		function() : ( vortexSphere, particleSystem, mine, blocker )
		{
			if ( IsValid_ThisFrame( blocker ) )
				blocker.Kill()
			if ( IsValid_ThisFrame( particleSystem ) )
			{
				particleSystem.Fire( "StopPlayEndCap" )
				particleSystem.Kill( 1.0 )
			}

			if ( IsValid_ThisFrame( vortexSphere ) )
			{
				StopSoundOnEntity( vortexSphere, "BubbleShield_Sustain_Loop" )
				EmitSoundOnEntity( vortexSphere, "BubbleShield_End" )
				vortexSphere.Kill()
			}

			// Kill the mine as well on completion or early termination
			if ( IsValid_ThisFrame( mine ) )
			{
				local finalOwner = mine.GetOwner()
				if ( IsValid( finalOwner ) && finalOwner.IsPlayer() )
					CleanupPlayerProximityMine( finalOwner, mine )
				else
					mine.Kill()
			}
		}
	)

	// Lifetime loop checking for owner validity
	// Measure against the clock: counting ticks runs long, because each Wait can overshoot
	local endTime = Time() + lifetime
	while ( Time() < endTime )
	{
		Wait( min( 0.25, endTime - Time() ) )

		if ( !IsValid( mine ) )
			return
		
		// Shield broke from damage
		if ( !IsValid( vortexSphere ) || vortexSphere.GetHealth() <= 0 )
			return

		local curOwner = mine.GetOwner()
		if ( !IsValid( curOwner ) || (curOwner.IsPlayer() && !IsAlive( curOwner )) )
			return
	}
}