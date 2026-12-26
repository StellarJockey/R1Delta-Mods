const HOLOGRAM_DEFAULT_WEAPON = "mp_weapon_rspn101"
const HOLOGRAM_RUN_DISTANCE = 1024   // max range in units (1 ft is about 16 units)


function OnWeaponPrimaryAttack( attackParams )
{
	local ownerPlayer = self.GetWeaponOwner()

	Assert( IsValid( ownerPlayer) && ownerPlayer.IsPlayer() )
	if ( IsValid( ownerPlayer ) && ownerPlayer.IsPlayer() )
	{
		if ( ownerPlayer.GetCinematicEventFlags() & CE_FLAG_CLASSIC_MP_SPAWNING )
			return 0

		if ( ownerPlayer.GetCinematicEventFlags() & CE_FLAG_INTRO )
			return 0
	}

	if ( IsServer() )
	{
		local duration = self.GetWeaponModSetting( "fire_duration" )

		thread StartHologram( ownerPlayer, duration )

		if ( GetPlayerActiveBurnCard( ownerPlayer ) == "bc_hologram_m2" )
			thread StartHologram( ownerPlayer, duration, false )
	}

	return 1
}

function StartHologram( player, duration, replaceOld = true )
{
    if ( replaceOld && "hologram" in player.s && IsValid( player.s.hologram ) )
        thread HologramKill( player.s.hologram )

	local hologram = CreateHologram( player )
	player.s.hologram <- hologram

	hologram.EndSignal( "OnDestroy" )
	hologram.EndSignal( "OnDeath" )
	player.EndSignal( "OnDeath" )
	player.EndSignal( "OnDestroy" )

	OnThreadEnd( function() : ( hologram ) {
		thread HologramKill( hologram )   // no-op if already dying
	})

	wait duration
}
Globalize( StartHologram )

function CreateHologram( player )
{
	local weaponName = GetHologramWeaponName( player )
	local atWeaponName = GetHologramATWeaponName( player )
	local hologram = CreateEntity( "npc_soldier" )
	local playerModel = player.GetModelName()
	local hologramModel = playerModel
	local name = player.IsPlayer() ? player.GetPlayerName() : player.s.pilotName  
	// NPC pilots store their name in s.pilotName

	// female models don't want to work...
	// presumably because they use a different skeleton from the NPC grunts

	if ( playerModel == IMC_FEMALE_BR )
		hologramModel = IMC_MALE_BR
	else if ( playerModel == IMC_FEMALE_CQ )
		hologramModel = IMC_MALE_CQ
	else if ( playerModel == IMC_FEMALE_DM )
		hologramModel = IMC_MALE_DM
	else if ( playerModel == MILITIA_FEMALE_BR )
		hologramModel = MILITIA_MALE_BR
	else if ( playerModel == MILITIA_FEMALE_CQ )
		hologramModel = MILITIA_MALE_CQ
	else if ( playerModel == MILITIA_FEMALE_DM )
		hologramModel = MILITIA_MALE_DM
	else
		hologramModel = playerModel

	hologram.SetModel( hologramModel )
	hologram.SetOrigin( player.GetOrigin() )
	hologram.SetAngles( player.GetAngles() )
	hologram.SetTeam( player.GetTeam() )
	hologram.SetTitle( name )
	hologram.SetName( name )

	if ( player.IsPlayer() && !IsCloaked( player ) )   // NPC pilots cloak themselves in UseNPCPilotTacAbility
		thread PlayerTempCloakOn( player )

	hologram.s.isHologram <- true
	hologram.s.IsSoldier <- false
	hologram.s.isPilot <- true
	SetNPCAsPilot( hologram, true )
	hologram.kv.allowshoot = 0
	hologram.SetAllowMelee( false )

	hologram.SetNoTargetSmartAmmo( true )
	SetCustomSmartAmmoTarget( hologram, false )

	GiveMinionWeapon( hologram, weaponName )
	if ( atWeaponName )
	{
		hologram.TakeActiveWeapon()
		hologram.GiveWeapon( atWeaponName )     // no mods, that's what crashed before
		hologram.kv.additionalequipment = atWeaponName
		hologram.s.atWeapon <- atWeaponName     // rocket system uses this instead of a random AT weapon
	}

	hologram.SetMaxHealth( 32000 )
	hologram.SetHealth( 32000 )
	hologram.SetInvulnerable()
	hologram.kv.squadname = "hologram_" + player.GetEntIndex()

	DispatchSpawn( hologram )

	hologram.NotSolid()
	hologram.kv.CollisionGroup = TRACE_COLLISION_GROUP_NONE
	hologram.SetMoveSpeedScale( 1.15 )
	hologram.PreferSprint( true )
	hologram.AllowFlee( false )
	hologram.AllowHandSignals( false )

	local best = FindForwardPoint( hologram, player )
	if ( best == null )
		best = hologram.GetOrigin()   // nowhere valid to go, so stay put

	thread RandomFlicker( hologram )
	thread HologramRushForward( hologram, best )

	return hologram
}
Globalize( CreateHologram )

function RandomFlicker( hologram )
{
	hologram.EndSignal( "OnDestroy" )
	hologram.EndSignal( "OnDeath" )

	local flicker = RandomFloat( 0.2, 0.4 )
	wait 1.0
	
    while ( IsValid( hologram ) && !( "dying" in hologram.s ) )
    {
		if ( RandomFloat( 0.0, 1.0 ) < 0.25 ) // small chance to flicker like they're a HUD glitch
			SniperCloak( hologram )
		
		hologram.SetCloakDuration( flicker, 0, flicker )

		wait RandomFloat( 1.0, 5.0 )
	}
}
Globalize( RandomFlicker )


function PlayerTempCloakOn( player )
{
	SniperCloak( player )
	EmitSoundOnEntity( player, "Cloak_On" )
	EmitSoundOnEntity( player, "Cloak_Sustain_Loop" )
	player.SetCloakDuration( 1.0, 3.0, 1.0 )

	thread HandleCloakEnd( player )
}
Globalize( PlayerTempCloakOn )

function FindForwardPoint( hologram, player )
{
	local origin = hologram.GetOrigin()
	local eyePos = player.EyePosition()
	local viewDir = player.IsPlayer() ? player.GetViewVector() : player.GetAngles().AnglesToForward()

	// What is the player looking at?
	local viewEnd = eyePos + viewDir * HOLOGRAM_RUN_DISTANCE
	local frac = TraceLineSimple( eyePos, viewEnd, player )
	local lookPos = eyePos + viewDir * ( HOLOGRAM_RUN_DISTANCE * frac - 32 )   // back off the surface a bit

	// Drop that point down to the floor
	local below = lookPos - Vector( 0, 0, 512 )
	local floorFrac = TraceLineSimple( lookPos, below, player )
	local floorPos = lookPos - Vector( 0, 0, 512 * floorFrac )

	// Find a nav node there; if there isn't one, try closer to the start
	local offset = floorPos - origin
	local up = Vector( 0, 0, 32 )
	for ( local scale = 1.0; scale > 0.15; scale -= 0.1 )
	{
		local target = origin + offset * scale
		local node = GetNearestNodeToPos( target )
		if ( node == null || node < 0 )
			continue

		local pos = GetNodePos( node, HULL_HUMAN )
		if ( Distance( pos, target ) > 150 )
			continue   // nearest node is too far from where we want to go

		if ( TraceLineSimple( target + up, pos + up, hologram ) < 1.0 )
			continue   // node is on the other side of a wall

		return pos
	}
	return null
}
Globalize( FindForwardPoint )

function HologramRushForward( hologram, best )
{
	hologram.EndSignal( "OnDestroy" )
	hologram.EndSignal( "OnDeath" )

	hologram.Anim_Stop()

	local assaultEnt = CreateStrictAssaultEnt( best, null, 64 )

	OnThreadEnd( function() : ( assaultEnt ) {
		if ( IsValid( assaultEnt ) )
			assaultEnt.Kill()
	})

	// keep the hologram on this point: if the game ever reports the assault
	// as finished, give it the same order again
	while ( true )
	{
		hologram.AssaultPointEnt( assaultEnt )
		hologram.WaitSignal( "OnFinishedAssault" )
		wait 0.1
	}
}
Globalize( HologramRushForward )

function GetHologramWeaponName( player )
{
	local weapon = player.GetActiveWeapon()
	if ( !IsValid( weapon ) )
		return HOLOGRAM_DEFAULT_WEAPON

	local name = weapon.GetClassname()

	switch ( name )
	{
		case "mp_weapon_rspn101":
		case "mp_weapon_car":
		case "mp_weapon_lmg":
		case "mp_weapon_hemlok":
		case "mp_weapon_shotgun":
		case "mp_weapon_r97":
		case "mp_weapon_smart_pistol":
		case "mp_weapon_dmr":
		case "mp_weapon_sniper":
		case "mp_weapon_g2":

		case "mp_weapon_sr_valkyrie":
		case "mp_weapon_sm12":
		case "mp_weapon_flatline":
		case "mp_weapon_volt":
		case "mp_weapon_pdw":
		case "mp_weapon_bow":
		
		case "mp_weapon_semipistol":
		case "mp_weapon_autopistol":
		case "mp_weapon_wingman":
		case "mp_weapon_twinb_shotgun":
		case "mp_weapon_wingman_elite":
		
			return name
	}

	return HOLOGRAM_DEFAULT_WEAPON
}
Globalize( GetHologramWeaponName )

function GetHologramATWeaponName( player )
{
	local weapon = player.GetActiveWeapon()
	if ( !IsValid( weapon ) )
		return null

	local name = weapon.GetClassname()
	switch ( name )
	{
		case "mp_weapon_rocket_launcher":
		case "mp_weapon_smr":
		case "mp_weapon_mgl":
		case "mp_weapon_defender":
			return name
	}
	return null
}
Globalize( GetHologramATWeaponName )

// Single removal path for timeout, player death, and replacement
function HologramKill( hologram )
{
	if ( !IsValid( hologram ) || "dying" in hologram.s )
		return
	hologram.s.dying <- true

	local weapon = hologram.GetActiveWeapon()
	if ( IsValid( weapon ) )
		weapon.Destroy()
	hologram.SetTitle( "" )

	EmitSoundAtPosition( hologram.GetOrigin(), "Object_Dissolve" )

	hologram.Dissolve( ENTITY_DISSOLVE_CHAR, Vector( 0, 0, 0 ), 0 )
	wait 1.0
	if ( IsValid( hologram ) )
		hologram.Destroy()
}
Globalize( HologramKill )

function HandleCloakEnd( player )
{
	player.EndSignal( "OnDeath" )
	player.EndSignal( "Disconnected" )
	player.EndSignal( "OnEMPPilotHit" )
	player.EndSignal( "OnChangedPlayerClass" )
	player.Signal( "OnStartCloak" )
	player.EndSignal( "OnStartCloak" )

	local duration = player.GetCloakEndTime() - Time()

	OnThreadEnd(
		function() : ( player )
		{
			if ( !IsValid( player ) )
				return

			StopSoundOnEntity( player, "Cloak_Sustain_Loop" ) // broken w/ looping sounds
			FadeOutSoundOnEntity( player, "Cloak_Sustain_Loop", 0.1 )
			if ( !IsCloaked( player ) )
				return

			if ( !IsAlive( player ) || !player.IsHuman() )
			{
				DisableCloak( player )
				return
			}

			local duration = player.GetCloakEndTime() - Time()
			if ( duration <= 0 )
			{
				DisableCloak( player )
			}
		}
	)

	local soundBufferTime = 3.45

	if ( duration > soundBufferTime )
	{
		wait ( duration - soundBufferTime )
		if ( !IsCloaked( player ) )
			return
		EmitSoundOnEntity( player, "Cloak_WarningToEnd" )
		wait soundBufferTime
	}
	else
	{
		wait duration
	}
}
Globalize( HandleCloakEnd )
