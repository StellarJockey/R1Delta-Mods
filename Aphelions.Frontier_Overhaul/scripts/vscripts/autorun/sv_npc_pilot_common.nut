function main()
{
	if ( IsLobby() )
		return

	AddSpawnCallback( "npc_soldier", NPC_Pilot_SpawnCallback )

	Minimap_PrecacheMaterial( "vgui/hud/threathud_runner_friendly" )
    Minimap_PrecacheMaterial( "vgui/hud/threathud_runner_enemy" )
}

function NPC_Pilot_SpawnCallback( npc )
{
	thread NPC_Pilot_PatchDelayed( npc )
}

function NPC_Pilot_PatchDelayed( npc )
{
	npc.EndSignal( "OnDestroy" )
	npc.EndSignal( "OnDeath" )

	WaitEndFrame() // lets the spawn function finish setting flags
	
	while ( "cbuddyHeld" in npc.s && npc.s.cbuddyHeld )
		wait 0.1

	NPC_Pilot_Patch( npc )
}

// This is to test and make the NPC Pilots more player-like
// Some of these have to be applied after the pilot already spawns
// Hence the weird delay bumber functions... whatever man it works

function NPC_Pilot_Patch( pilot )
{
	if ( !(IsReskinnedPilot( pilot ) ) && !( IsGhostPilot( pilot ) ) )
		return

	if ( !IsValid( pilot ) || !IsAlive( pilot ) )
		return

	local alertVal = ( "alert" in pilot.s && !pilot.s.alert ) ? 0 : 1

	pilot.PreferSprint( true )
	pilot.SetHearingSensitivity( 10 )
    pilot.AllowFlee( false )
	pilot.AllowHandSignals( true )
	pilot.s.useRPGPreference <- RPG_USE_ALWAYS
	pilot.SetMoveSpeedScale( 1.15 )

	local isSniper = false

	local activeWeapon = pilot.GetActiveWeapon()
	if ( activeWeapon != null )
	{
		local activeWeaponClassname = activeWeapon.GetClassname()
		switch ( activeWeaponClassname )
		{
			case "mp_weapon_dmr":
			case "mp_weapon_sniper":
			case "mp_weapon_sr_valkyrie":
				isSniper = true
				break
		}
	}

	pilot.kv.maxEnemyDist = isSniper ? 120000 : 16000
	pilot.kv.alwaysalert = alertVal

	if ( IsReskinnedPilot( pilot ) )
	{
		pilot.SetAISettings( "fireteam_pilot" )
		pilot.SetMaxHealth( 200 )
		pilot.SetHealth( 200 )
	
		pilot.kv.reactChance = 0
		pilot.kv.reactFriendlyChance = 100

		pilot.Minimap_SetDefaultMaterial( "vgui/hud/threathud_runner_friendly" )
		pilot.Minimap_SetEnemyMaterial( "vgui/hud/threathud_runner_enemy" )
		pilot.Minimap_SetFriendlyMaterial( "vgui/hud/threathud_runner_friendly" )
	}
	else if ( IsGhostPilot( pilot ) )
	{
		pilot.SetAISettings( "ghost_pilot" )
		pilot.SetMaxHealth( 300 )
		pilot.SetHealth( 300 )

		pilot.kv.reactChance = 0
		pilot.kv.reactFriendlyChance = 0

		pilot.Minimap_Hide( TEAM_IMC, null )
		pilot.Minimap_Hide( TEAM_MILITIA, null )
	}
	
}

main()