function main()
{
	if ( IsLobby() )
		return

	AddDamageCallback( "player", Drone_Titan_DamageFix )
	AddDamageCallback( "npc_titan", Drone_Titan_DamageFix )
}

// You can't change the damage scale for the yh803 turret via a weapon mod
// So you have to intercept it via a damage callback... which is really dumb

function Drone_Titan_DamageFix( victim, damageInfo )
{
	if ( !IsValid( victim ) || !IsAlive( victim ) || !victim.IsTitan() )
		return

	local damageSourceID = damageInfo.GetDamageSourceIdentifier()
	if ( damageSourceID != eDamageSourceId.mp_weapon_yh803_bullet )
		return
		
	local isCombatDrone = false
	foreach ( mod in GetWeaponModsFromDamageInfo( damageInfo ) )
	{
		if ( mod == "combat_drone_dmg" )
		{
			isCombatDrone = true
			break
		}
	}

	if ( isCombatDrone )
	{
		local damage = damageInfo.GetDamage()
		damageInfo.SetDamage( damage * 0.25 )
	}
}

main()