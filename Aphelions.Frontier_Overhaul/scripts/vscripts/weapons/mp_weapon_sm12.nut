
function OnWeaponPrimaryAttack( attackParams )
{
	self.EmitWeaponNpcSound( LOUD_WEAPON_AI_SOUND_RADIUS_MP, 0.2 )
	ShotgunBlast( attackParams.pos, attackParams.dir, 8, damageTypes.LargeCaliber | DF_SPECTRE_GIB | DF_SHOTGUN )

	return 1
}

function OnWeaponNpcPrimaryAttack( attackParams )
{
	self.EmitWeaponNpcSound( LOUD_WEAPON_AI_SOUND_RADIUS_MP, 0.2 )
	ShotgunBlast( attackParams.pos, attackParams.dir, 8, damageTypes.LargeCaliber )
	
	return 1
}

function OnWeaponBulletHit( hitParams )
{
}

function OnWeaponStartZoomIn()
{
	HandleWeaponSoundZoomIn( self, "Weapon_EVA8.ADS_In" )
}

function OnWeaponStartZoomOut()
{
	HandleWeaponSoundZoomOut( self, "Weapon_EVA8.ADS_Out" )
}

function OnWeaponActivate( activateParams )
{

}