// Dropship buddies: NPC Pilots ride the intro dropship with the human player,
// head to the frontline like drop pod squads, and run for the evac dropship in the epilogue.

BUDDIES_PER_SHIP <- [ 3, 2 ]	// buddies on ship 1 (yours) and ship 2; each is also limited by free seats

function Buddies_IsAlive( npc )
{
	return IsValid( npc ) && IsAlive( npc )
}

// Shared by intro and evac: stop normal AI, make the NPC untouchable and glue it to the ship
function Buddies_Attach( npc, ship )
{
	npc.DisableBehavior( "Assault" )
	npc.SetInvulnerable()
	npc.SetNoTarget( true )
	npc.SetParent( ship, "ORIGIN" )
	npc.MarkAsNonMovingAttachment()
	npc.s.cbuddyHeld <- true
}

// INTRO: runs once per intro dropship (hooked below)
function Buddies_OnDropshipSpawned( ship, anim )
{
	if ( IsWaveSpawnDropship( ship ) )
		return
	
	if ( !IsNPCSpawningEnabled() )
		return

	local team = ship.GetTeam()

	// Position of this ship in the team's list (Squirrel 2 arrays have no .find)
	local shipIndex = 0
	foreach ( i, s in level.classicMPDropships[ team ] )
	{
		if ( s == ship )
			shipIndex = i
	}

	// Seats taken by real players (4 per ship); buddies fill the rest
	local firstSeat = level.dropshipSpawnPlayerList[ team ].len() - 4 * shipIndex
	firstSeat = max( 0, min( 4, firstSeat ) )

	local count = min( 4 - firstSeat, BUDDIES_PER_SHIP[ shipIndex ] )
	if ( count <= 0 )
		return

	// Same squad plumbing as drop pod squads
	local squadIndex = GetIndexSmallestSquad( team )
	local squadName = MakeSquadName( team, squadIndex )

	local buddies = []
	for ( local seat = firstSeat; seat < firstSeat + count; seat++ )
	{
		local npc = SpawnPilotInfantry( team, squadName, ship.GetOrigin(), ship.GetAngles(), false, null, true, true )
		buddies.append( npc )
		thread Buddies_Ride( npc, ship, seat )
	}

	thread Buddies_SendToFrontline( buddies, squadName, squadIndex )
}

// One buddy: ride idle anim, jump anim, then hand back to normal AI
function Buddies_Ride( npc, ship, seat )
{
	ship.EndSignal( "OnDestroy" )
	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )

	OnThreadEnd(
		function() : ( npc )
		{
			if ( !IsValid( npc ) )
				return
			npc.ClearParent()
			npc.Anim_Stop()
			npc.ClearInvulnerable()
			npc.SetNoTarget( false )
			npc.LerpSkyScale( SKYSCALE_DEFAULT, 0.5 )
			npc.EnableBehavior( "Assault" )
			npc.s.cbuddyHeld <- false
		}
	)

	Buddies_Attach( npc, ship )
	npc.LerpSkyScale( SKYSCALE_CLASSIC_ACTOR, 0.1 )
	npc.Show()

	waitthread PlayAnim( npc, level.dropshipIdleAnimsList[ seat ], ship, "ORIGIN" )
	waitthread PlayAnim( npc, level.dropshipJumpAnimsList[ seat ], ship, "ORIGIN" )

	npc.ClearParent()
	thread PlayAnimGravity( npc, "Jump_float_MP" )
	while ( !npc.IsOnGround() )
		wait 0.1
}

// Once everyone is off the ship, give the group a frontline assault
function Buddies_SendToFrontline( buddies, squadName, squadIndex )
{
	FlagWait( "FrontlineInitiated" )

	// wait (max 15s) until no living buddy is still parented to the ship
	for ( local t = 0; t < 30; t++ )
	{
		local riding = false
		foreach ( npc in buddies )
		{
			if ( Buddies_IsAlive( npc ) && IsValid( npc.GetParent() ) )
				riding = true
		}
		if ( !riding )
			break
		wait 0.5
	}
	wait 1.0

	ArrayRemoveInvalid( buddies )
	if ( buddies.len() == 0 )
		return

	// Mode-aware assault for the whole squad if it fits, otherwise just the buddies
	local squad = GetNPCArrayBySquad( squadName )
	if ( squad.len() > 0 && squad.len() <= 4 )
		ScriptedSquadAssault( squad, squadIndex )
	else
		SquadAssaultFrontline( buddies, squadIndex )
}

// Hooks
function Buddies_Init()
{
	while ( !( "onWaveSpawnDropshipSpawned" in level ) || !( "ent" in level ) )
		wait 0.1

	AddCallback_OnWaveSpawnDropshipSpawned( Buddies_OnDropshipSpawned )
}
thread Buddies_Init()
