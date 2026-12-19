function main()
{
	if ( IsLobby() )
		return

	AddDamageCallback( "player", Skull_Pierce_Damage )
	AddDamageCallback( "npc_soldier", Skull_Pierce_Damage )
	AddDamageCallback( "npc_spectre", Skull_Pierce_Damage )
}

// You can't change the headshot damage scale via a weapon mod
// So you have to intercept it via a damage callback ...which is really dumb

function Skull_Pierce_Damage( victim, damageInfo )
{
	if ( !IsValid( victim ) )
		return

	if ( !victim.IsHumanSized() )
		return

	if ( !( damageInfo.GetCustomDamageType() & DF_HEADSHOT ) )
		return

	local hasSkullPiercer = false
	foreach ( mod in GetWeaponModsFromDamageInfo( damageInfo ) )
	{
		if ( mod == "skull_piercer" )
		{
			hasSkullPiercer = true
			break
		}
	}

	if ( hasSkullPiercer )
		damageInfo.SetDamage( victim.GetMaxHealth() + 1 )
}

main()