// Dropship buddies: NPC Pilots ride the intro dropship with the human player,
// head to the frontline like drop pod squads, and run for the evac dropship in the epilogue.

const BUDDY_MAX = 3				// buddies per team
const BUDDY_BOARD_DIST = 350	// how close (2D) to the evac point before they hop on

// INTRO: runs once per intro dropship (hooked below)
function Buddies_OnDropshipSpawned( ship, anim )
{
	if ( IsWaveSpawnDropship( ship ) )
		return

	local team = ship.GetTeam()
	if ( !Buddies_TeamHasHuman( team ) )
		return

	// Where is this ship in the team's list? (ships fill 4 + 4; Squirrel 2 arrays have no .find)
	local ships = level.classicMPDropships[ team ]
	local shipIndex = 0
	foreach ( i, s in ships )
	{
		if ( s == ship )
			shipIndex = i
	}

	// first ship of a new intro -> start fresh
	if ( shipIndex == 0 )
	{
		level.buddiesSpawned = 0
		level.buddyList = []
	}

	// Seats already taken by real players, then free seats up to the buddy cap
	local firstSeat = level.dropshipSpawnPlayerList[ team ].len() - 4 * shipIndex
	firstSeat = max( 0, min( 4, firstSeat ) )

	local count = min( 4 - firstSeat, BUDDY_MAX - level.buddiesSpawned )
	if ( count <= 0 )
		return
	level.buddiesSpawned += count

	// Same squad plumbing as drop pod squads
	local squadIndex = GetIndexSmallestSquad( team )
	local squadName = MakeSquadName( team, squadIndex )

	local buddies = []
	for ( local seat = firstSeat; seat < firstSeat + count; seat++ )
	{
		local npc = SpawnPilotInfantry( team, squadName, ship.GetOrigin(), ship.GetAngles(), false, null, true, true )
		buddies.append( npc )
		level.buddyList.append( npc )
		thread Buddies_Ride( npc, ship, seat )
	}

	thread Buddies_SendToFrontline( buddies, squadName, squadIndex )
}

function Buddies_TeamHasHuman( team )
{
	foreach ( p in GetPlayerArrayOfTeam( team ) )
	{
		if ( !p.IsBot() )
			return true
	}
	return false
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
		}
	)

	npc.DisableBehavior( "Assault" )
	npc.SetInvulnerable()
	npc.SetNoTarget( true )
	npc.SetParent( ship, "ORIGIN" )
	npc.MarkAsNonMovingAttachment()
	npc.LerpSkyScale( SKYSCALE_CLASSIC_ACTOR, 0.1 )
	npc.Show()

	waitthread PlayAnim( npc, level.dropshipIdleAnimsList[ seat ], ship, "ORIGIN" )
	waitthread PlayAnim( npc, level.dropshipJumpAnimsList[ seat ], ship, "ORIGIN" )
}

// Once everyone is off the ship, give the group a frontline assault
function Buddies_SendToFrontline( buddies, squadName, squadIndex )
{
	FlagWait( "FrontlineInitiated" )

	// wait until nobody is still parented to the ship (dead/invalid buddies don't count)
	for ( local t = 0; t < 30; t++ )
	{
		local riding = false
		foreach ( npc in buddies )
		{
			if ( IsValid( npc ) && IsAlive( npc ) && IsValid( npc.GetParent() ) )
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

// EPILOGUE: run to the evac point, climb aboard (anim hijack), leave with the ship
// Waits for each evac dropship and sends the living buddies of the evac team to it
function Buddies_EvacWatch()
{
	while ( true )
	{
		local dropship = level.ent.WaitSignal( "EvacDropship" ).dropship

		foreach ( seat, npc in level.buddyList )
		{
			if ( IsValid( npc ) && IsAlive( npc ) && npc.GetTeam() == level.evacTeam )
				thread Buddies_Evac( npc, dropship, seat )
		}
	}
}

function Buddies_Evac( npc, dropship, seat )
{
	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )
	dropship.EndSignal( "OnDeath" )
	dropship.EndSignal( "OnDestroy" )
	FlagEnd( "EvacFinished" )

	OnThreadEnd(
		function() : ( npc, dropship )
		{
			if ( !IsValid( npc ) || !IsAlive( npc ) )
				return
			if ( !( "buddyBoarded" in npc.s ) )
				return	// never made it aboard: normal AI carries on

			if ( IsValid( dropship ) && IsAlive( dropship ) )
			{
				npc.Destroy()	// ship got away with them
			}
			else
			{
				npc.ClearParent()	// ship was shot down
				npc.Kill()
			}
		}
	)

	// 1. run to the evac point
	local node = level.evacNode.GetOrigin()
	npc.StayPut( false )
	thread SendAIToAssaultPoint( npc, node, null, 200 )

	// 2. hop on once the ship is ready to load and we're close enough
	while ( true )
	{
		if ( Flag( "EvacShipLeave" ) )
			return

		local pos = npc.GetOrigin()
		local dist = Distance( Vector( pos.x, pos.y, 0 ), Vector( node.x, node.y, 0 ) )
		if ( Flag( "EvacShipArrive" ) && dist < BUDDY_BOARD_DIST )
			break

		wait 0.5
	}

	// 3. same hijack as the intro: parent to the ship and play a seat anim
	npc.Signal( "OnFinishedAssault" )	// ends the assault thread
	npc.DisableBehavior( "Assault" )
	npc.SetInvulnerable()
	npc.SetNoTarget( true )
	npc.SetParent( dropship, "ORIGIN" )
	npc.MarkAsNonMovingAttachment()
	npc.s.buddyBoarded <- true

	while ( true )
		waitthread PlayAnim( npc, level.dropshipIdleAnimsList[ seat ], dropship, "ORIGIN" )
}

// For _evac.nut's takeoff loop: true while a buddy is still on its way to the ship
function Buddies_AnyStillRunning()
{
	foreach ( npc in level.buddyList )
	{
		if ( IsValid( npc ) && IsAlive( npc ) && npc.GetTeam() == level.evacTeam && !( "buddyBoarded" in npc.s ) )
			return true
	}
	return false
}

// Hooks
function Buddies_Init()
{
	while ( !( "onWaveSpawnDropshipSpawned" in level ) || !( "ent" in level ) )
		wait 0.1

	level.buddiesSpawned <- 0
	level.buddyList <- []
	AddCallback_OnWaveSpawnDropshipSpawned( Buddies_OnDropshipSpawned )
	thread Buddies_EvacWatch()
}
thread Buddies_Init()
