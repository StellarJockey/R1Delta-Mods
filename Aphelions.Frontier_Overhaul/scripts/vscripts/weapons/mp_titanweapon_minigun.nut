AMMO_BODYGROUP_COUNT <- 6
chargeDownSoundDuration <- 1.0

RegisterSignal( "OnDeactivate" )
const MINIGUN_COOL_DELAY = 1.0
const MINIGUN_COOLDOWN_TIME = 5.0
const MINIGUN_COOLDOWN_VENT_MOD = 3.5
const TITAN_SLOW_SPEED = 0.5
const TITAN_SLOW_SPEED_ALLOYS = 0.65
const MINIGUN_REGEN_RATE = 25.0         // regens 25 ammo per second

function OnWeaponActivate( activateParams )
{
    UpdateViewmodelAmmo()
    
    // Initialize tracking variables if they don't exist
    local vars = ["lastFireTime", "overheatEndTime", "lastRegenTime", "partialAmmo"]
    foreach( v in vars )
    {
        if ( !( v in self.s ) )
            self.s[v] <- 0
    }
    
    local bools = ["overheatNotificationShown", "clientOverheatNotified", "wasOverheating"]
    foreach( b in bools )
    {
        if ( !( b in self.s ) )
            self.s[b] <- false
    }

	local weaponOwner = self.GetWeaponOwner()
	if ( !IsValid_ThisFrame( weaponOwner ) )
		return
        
 
	SetLoopingWeaponSound_1p3p( "Weapon.XO16_fire_first", "Weapon.minigun_fire_loop", "Weapon.XO16_fire_last",
		                        "Weapon.XO16_fire_first_3P", "Weapon.minigun_fire_loop_3P", "XO16_fire_last_3P" )

    thread MinigunMovementThink( self )
}

function OnWeaponDeactivate( deactivateParams )
{
    self.Signal( "OnDeactivate" )

    if ( IsServer() )
    {
        local owner = self.GetWeaponOwner()
        if ( IsValid( owner ) )
            owner.SetMoveSpeedScale( 1.0 )
    }

    if ( IsClient() )
    {
        local owner = self.GetWeaponOwner()
        if ( IsValid( owner ) && owner == GetLocalViewPlayer() && !owner.GetDoomedState() )
        {
            local cockpit = owner.GetCockpit()
            if ( IsValid( cockpit ) && "crosshairHealthLabel" in cockpit.s )
                cockpit.s.crosshairHealthLabel.Hide()
        }
    }
}

function MinigunMovementThink( weapon )
{
    weapon.EndSignal( "OnDestroy" )
    weapon.EndSignal( "OnDeactivate" )

    local isServer = IsServer()
    local isClient = IsClient()

    while ( true )
    {
        local owner = weapon.GetWeaponOwner()
        if ( IsValid( owner ) )
        {
            if ( isServer && !owner.IsNPC() )
                ServerMinigunLogic( weapon, owner )
            else if ( isClient && owner == GetLocalViewPlayer() )
                ClientMinigunLogic( weapon, owner )
        }
        wait 0.025
    }
}

function ServerMinigunLogic( weapon, owner )
{
    local currentTime = Time()
    local maxAmmo = weapon.GetWeaponModSetting( "ammo_clip_size" )
    local isOverheated = currentTime < weapon.s.overheatEndTime
    local isFiring = !isOverheated && (currentTime - weapon.s.lastFireTime < 0.25)

    // Overheat only locks the trigger; ammo regenerates below as usual
    if ( isOverheated )
    {
        weapon.SetNextAttackAllowedTime( weapon.s.overheatEndTime )

        if ( !weapon.s.overheatNotificationShown )
            EmitSoundOnEntity( owner, "titan_dryfire" )
    }
    weapon.s.overheatNotificationShown = isOverheated

    local speedScale = ( weapon.HasMod( "lighter_alloys" ) ? TITAN_SLOW_SPEED_ALLOYS : TITAN_SLOW_SPEED )
    owner.SetMoveSpeedScale( isFiring ? speedScale : 1.0 )

    // Ammo regen logic
    local currentAmmo = weapon.GetWeaponPrimaryClipCount()
    if ( currentAmmo < maxAmmo && (currentTime - weapon.s.lastFireTime > MINIGUN_COOL_DELAY) )
    {
        weapon.s.partialAmmo += ((currentTime - weapon.s.lastRegenTime) * MINIGUN_REGEN_RATE)
        local ammoToAdd = weapon.s.partialAmmo.tointeger()

        if ( ammoToAdd > 0 )
        {
            weapon.SetWeaponPrimaryClipCount( min( maxAmmo, currentAmmo + ammoToAdd ) )
            weapon.s.partialAmmo -= ammoToAdd
        }
    }
    else
    {
        weapon.s.partialAmmo = 0.0
    }
    weapon.s.lastRegenTime = currentTime
}

function ClientMinigunLogic( weapon, owner )
{
    local cockpit = owner.GetCockpit()
    if ( !IsValid( cockpit ) || !("crosshairHealthLabel" in cockpit.s) || owner.GetDoomedState() )
        return

    local isOverheated = (Time() < weapon.s.overheatEndTime)
    
    if ( isOverheated && !weapon.s.clientOverheatNotified )
    {
        cockpit.s.crosshairHealthLabel.SetText( "[WEAPON OVERHEATED]" )
        cockpit.s.crosshairHealthLabel.SetColor( 255, 50, 50, 255 )
        cockpit.s.crosshairHealthLabel.Show()
        weapon.s.clientOverheatNotified = true
    }
    else if ( !isOverheated && weapon.s.clientOverheatNotified )
    {
        cockpit.s.crosshairHealthLabel.Hide()
        weapon.s.clientOverheatNotified = false
    }
}

function OnWeaponPrimaryAttack( attackParams )
{
    self.EmitWeaponNpcSound( LOUD_WEAPON_AI_SOUND_RADIUS_MP, 0.2 )

    self.s.lastFireTime = Time()
    self.FireWeaponBullet( attackParams.pos, attackParams.dir, 1, damageTypes.LargeCaliber | DF_STOPS_TITAN_REGEN )
    // self.FireWeaponBullet( attackParams.pos, attackParams.dir, 1, damageTypes.Electric | DF_STOPS_TITAN_REGEN )

    // Standard overheat lasts 5 (4 + 1) seconds
    // Venting mod lasts 3.5 (2.5 + 1) seconds
    local overheatTime = ( self.HasMod( "improved_venting" ) ? MINIGUN_COOLDOWN_VENT_MOD : MINIGUN_COOLDOWN_TIME )

    if ( self.GetWeaponPrimaryClipCount() <= 1 )
    {
        self.s.overheatEndTime = Time() + overheatTime
        if ( IsServer() )
        {
            self.SetNextAttackAllowedTime( self.s.overheatEndTime )
            self.SetWeaponPrimaryClipCount( 0 )
        }
    }
}

function OnWeaponNpcPrimaryAttack( attackParams )
{
    self.FireWeaponBullet( attackParams.pos, attackParams.dir, 1, damageTypes.LargeCaliber | DF_STOPS_TITAN_REGEN )
	// self.FireWeaponBullet( attackParams.pos, attackParams.dir, 1, damageTypes.Electric | DF_STOPS_TITAN_REGEN )
	self.EmitWeaponNpcSound( LOUD_WEAPON_AI_SOUND_RADIUS, 0.2 )
}

function OnWeaponChargeBegin( chargeParams )
{
    StopSoundOnEntity( self, "Weapon_Titan_Minigun_WindDown" )
    if( IsClient() )
        EmitSoundOnEntityWithSeek( self, "Weapon_Titan_Minigun_WindUp", self.GetWeaponChargeTime() )
}

function OnWeaponChargeEnd( chargeParams )
{
    if ( IsClient() && InPrediction() && !IsFirstTimePredicted() )
		return

	local chargeFraction = self.GetWeaponChargeFraction()
	local seekFrac = chargeDownSoundDuration * chargeFraction
	local seekTime = max( (1 - (seekFrac * chargeDownSoundDuration)), 0 )

    StopSoundOnEntity( self, "Weapon_Titan_Minigun_WindUp" )
    EmitSoundOnEntity( self, "Weapon_Titan_Minigun_WindDown" )

	if ( IsClient() )
		EmitSoundOnEntityWithSeek( self, "Weapon_Titan_Minigun_WindDown", seekTime )
	else
		EmitSoundOnEntityExceptToPlayerWithSeek( self, self.GetWeaponOwner(), "Weapon_Titan_Minigun_WindDown", seekTime )

}

function OnWeaponStartZoomIn()
{
    HandleWeaponSoundZoomIn( self, "Weapon_40mm.ADS_In" )
}

function OnWeaponStartZoomOut()
{
    HandleWeaponSoundZoomOut( self, "Weapon_40mm.ADS_Out" )
}

function OnWeaponOwnerChanged( changeParams )
{
	if ( IsClient() )
	{
		if ( changeParams.newOwner != null && changeParams.newOwner == GetLocalViewPlayer() )
			UpdateViewmodelAmmo()
	}
}

// Sets the orange glow's strength: 0 at full ammo, 1 at empty
function VMTCallback_MinigunAmmoCharge( ent )
{
	local weapon = ent
	if ( ent.IsPlayer() )
		weapon = ent.GetActiveWeapon()
	else if ( !( "GetWeaponPrimaryClipCount" in ent ) )   // first-person viewmodel
		weapon = GetLocalViewPlayer().GetActiveWeapon()

	if ( !IsValid( weapon ) || weapon.GetClassname() != "mp_titanweapon_minigun" )
		return 0.0

	// ammo count can only be read on your own weapon
	if ( weapon.GetWeaponOwner() != GetLocalViewPlayer() )
		return 0.0

	// clip sizes must match the weapon .txt
	local maxAmmo = 100.0
	if ( weapon.HasMod( "ammo_belt" ) )
		maxAmmo = 140.0
	if ( weapon.HasMod( "burn_mod_thunderbolt" ) )
		maxAmmo = 200.0

	local depletion = 1.0 - ( weapon.GetWeaponPrimaryClipCount() / maxAmmo )
	return max( 0.0, min( 1.0, depletion / 0.5) ) // heat visual peaks at 50%
}
Globalize( VMTCallback_MinigunAmmoCharge )
