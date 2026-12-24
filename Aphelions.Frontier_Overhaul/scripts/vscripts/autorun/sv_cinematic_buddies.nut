// Campaign (cinematic) intros: NPC Pilots fill the free seats of the intro dropships / drop pods and play
// the same per-seat sequences a player in that seat would (level.cinematicSlots -> slot.s.sequences).
// Companion to sv_dropship_buddies.nut: reuses Buddies_Attach, Buddies_IsAlive
// and the squad assault calls from it.
//
// Covers every intro that goes through SpawnCinematicDropship / SpawnCinematicDropPod.
// Teams whose humans spawn on the ground (Cinematic_*SpawnOnGround, e.g. Airbase) get buddies standing
// around the first human in the idle pose. Angel City has no slots: mp_angel_city.nut calls
// CBuddies_AngelCityShip / CBuddies_AngelCityGround.

CBUDDIES_PER_GROUP <- [ 3, 2 ]		// buddies for the 1st / 2nd ship (or pod group) of a team; also limited by free seats
const CBUDDIES_CLAIM_DELAY = 0.5	// humans take their seats right after ReadyToStartMatch; buddies take what is left
const CBUDDIES_MAX_HOLD = 40		// safety: never hold a buddy longer than this after it lands

CBUDDIES_IDLES <- [ "pt_titan_briefingA_guy1_idle", "pt_titan_briefingA_guy2_idle", "pt_titan_briefingA_guy3_idle" ]

function CBuddies_Init()
{
	while ( !( "ent" in level ) || !( "cinematicSlots" in level ) )
		wait 0.1

	if ( GetCinematicMode() )
		thread CBuddies_Intro()
}

function CBuddies_Intro()
{
	FlagWait( "ReadyToStartMatch" )

	if ( !IsNPCSpawningEnabled() )
		return

	wait CBUDDIES_CLAIM_DELAY

	if ( GetGameState() >= eGameState.Playing )
		return

	foreach ( team in [ TEAM_IMC, TEAM_MILITIA ] )
	{
		if ( !CBuddies_TeamHasSeatedHuman( team ) )
		{
			if ( CBuddies_TeamSpawnsOnGround( team ) )
				thread CBuddies_GroundGroup( team, [ "IntroDone" ] )
			continue
		}

		foreach ( groupIndex, group in level.cinematicSlots[ team ] )
		{
			if ( groupIndex >= CBUDDIES_PER_GROUP.len() )
				break

			CBuddies_FillGroup( team, group, CBUDDIES_PER_GROUP[ groupIndex ] )
		}
	}
}

function CBuddies_TeamSpawnsOnGround( team )
{
	return Flag( team == TEAM_IMC ? "Cinematic_IMCSpawnOnGround" : "Cinematic_MilitiaSpawnOnGround" )
}

function CBuddies_TeamHasSeatedHuman( team )
{
	foreach ( group in level.cinematicSlots[ team ] )
	{
		foreach ( slot in group.slots )
		{
			if ( !IsValid( slot ) )
				continue

			local occupant = slot.s.cinematicPlayer
			if ( occupant && IsValid( occupant ) && occupant.IsPlayer() && !occupant.IsBot() )
				return true
		}
	}
	return false
}

// same squad plumbing as drop pod squads
function CBuddies_NewSquad( team )
{
	local index = GetIndexSmallestSquad( team )
	return { index = index, name = MakeSquadName( team, index ) }
}

function CBuddies_SpawnPilot( team, squad, origin, angles )
{
	local npc = SpawnPilotInfantry( team, squad.name, origin, angles, false, null, true, true )

	// SpawnPilotInfantry starts NPCPilotRoamThink, which sends idle pilots off to roam; it skips held buddies
	npc.s.cbuddyHeld <- true
	return npc
}

function CBuddies_FillGroup( team, group, quota )
{
	local free = []
	foreach ( slot in group.slots )
	{
		if ( !IsValid( slot ) )
			continue

		if ( slot.s.type == "evac" )	// epilogue seats, not an intro
			return

		if ( !slot.s.cinematicPlayer )
			free.append( slot )
	}

	local count = min( free.len(), quota )
	if ( count <= 0 )
		return

	local squad = CBuddies_NewSquad( team )
	local buddies = []
	for ( local i = 0; i < count; i++ )
	{
		local slot = free[ i ]
		local ref = slot.s.ref
		local npc = CBuddies_SpawnPilot( team, squad, ref.GetOrigin(), ref.GetAngles() )

		// claim the seat so a late human doesn't get put in the same one
		slot.s.cinematicPlayer = npc

		buddies.append( npc )
		// our own reference to the sequences: the slot is killed when the spawn window closes
		thread CBuddies_Ride( npc, ref, slot.s.sequences )
	}

	thread CBuddies_SendToFrontline( buddies, squad )
}

// One buddy: play the seat's sequences, land, then hold until the human players are released
function CBuddies_Ride( npc, ref, sequences )
{
	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )
	ref.EndSignal( "OnDestroy" )

	OnThreadEnd( function() : ( npc )
	{
		if ( IsValid( npc ) && HasAnimEvent( npc, "SkyScaleDefault" ) )
			DeleteAnimEvent( npc, "SkyScaleDefault", CBuddies_SkyScaleDefault )

		CBuddies_Release( npc )
	} )

	Buddies_Attach( npc, ref )	// Assault off, invulnerable, no-target, parented
	npc.Show()

	// The intro ships/pods are drawn through the skybox on some maps. Players get the *_PLAYER scale from the
	// event's server state funcs; scripted actors (the hero NPCs) must set the *_ACTOR scale themselves.
	thread CBuddies_ActorSkyScale( npc, ref )

	if ( GetMapName() == "mp_o2" && npc.GetTeam() == TEAM_IMC )
	{
		// the pod and its captain are drawn in the viewmodel pass from re-entry until the pod has landed
		// (RenderDropPodWithViewModels); anything not drawn that way disappears for that stretch
		thread CBuddies_O2IMCRenderWithViewModels( npc )
	}
	else
	{
		// the seat anims fire this event when a player's scale goes back to normal (the jump); same hook the heroes use
		AddAnimEvent( npc, "SkyScaleDefault", CBuddies_SkyScaleDefault )
	}

	local exitedPod = false

	foreach ( index, sequence in sequences )
	{
		// some sequences wait for the ship's own anim (e.g. "deploy")
		if ( sequence.syncWithRef )
			ref.WaitSignal( sequence.syncWithRefSignal ? sequence.syncWithRefSignal : "CinematicEventAnim" )

		// A player's sequence keeps following the ship even when noParent is set, a scripted NPC anim does not,
		// so stay parented for the whole ride. The pod exit is the exception: the game's own pod pilot
		// unparents before the exit anim (DropPodAIPart4).
		local isPodExit = ( index == sequences.len() - 1 ) && sequence.syncWithRef && sequence.attachment == "TurretAttach"

		if ( isPodExit )
		{
			exitedPod = true
			wait 0.1
			npc.ClearParent()
		}
		else
		{
			npc.SetParent( ref, sequence.attachment )
			npc.MarkAsNonMovingAttachment()
		}

		if ( sequence.teleport && !isPodExit )
			thread PlayAnimTeleport( npc, sequence.thirdPersonAnim, ref, sequence.attachment )
		else
			thread PlayAnim( npc, sequence.thirdPersonAnim, ref, sequence.attachment )

		// hand-built sequences (Angel City) can start part-way in, to match a ship anim that does
		if ( "initialTime" in sequence && sequence.initialTime )
			npc.Anim_SetInitialTime( sequence.initialTime )

		// the threaded anim only starts next frame; without this WaittillAnimDone can return instantly
		wait 0

		CBuddies_WaitForSequenceEnd( sequences, npc, index, ref )
	}

	// same landing as sv_dropship_buddies; a pod exit anim already ends on the ground, so no float pose there
	npc.ClearParent()
	npc.LerpSkyScale( SKYSCALE_DEFAULT, 0.5 )
	if ( !exitedPod )
	{
		thread PlayAnimGravity( npc, "Jump_float_MP" )

		local floatGiveUp = Time() + 5.0
		while ( !npc.IsOnGround() && Time() < floatGiveUp )
			wait 0.1
	}

	// on the ground: stand idle until the humans of this team are out of the cinematic too
	npc.Anim_Stop()
	thread PlayAnimGravity( npc, CBUDDIES_IDLES[ RandomInt( CBUDDIES_IDLES.len() ) ] )

	local team = npc.GetTeam()
	local giveUp = Time() + CBUDDIES_MAX_HOLD
	while ( CBuddies_TeamHumansInCinematic( team ) && Time() < giveUp )
		wait 0.1
}

// Hand the buddy back to normal AI. It stays invulnerable and untargetable until the match is live.
function CBuddies_Release( npc )
{
	if ( !IsValid( npc ) )
		return

	npc.ClearParent()
	npc.Anim_Stop()
	npc.LerpSkyScale( SKYSCALE_DEFAULT, 0.5 )
	npc.s.cbuddyReleased <- true
	npc.s.cbuddyHeld <- false
	npc.EnableBehavior( "Assault" )
	if ( "cbuddyFollowOff" in npc.s )
		npc.EnableBehavior( "Follow" )
	thread CBuddies_ArmAtPlaying( npc )
}

function CBuddies_ArmAtPlaying( npc )
{
	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )

	while ( GetGameState() < eGameState.Playing )
		wait 0.1

	npc.ClearInvulnerable()
	npc.SetNoTarget( false )
}

// true while any human of the team is still playing its cinematic seat sequence
function CBuddies_TeamHumansInCinematic( team )
{
	foreach ( p in GetPlayerArrayOfTeam( team ) )
	{
		if ( !p.IsBot() && "cinematicSlot" in p.s && p.s.cinematicSlot )
			return true
	}
	return false
}

// Mirror of RenderDropPodWithViewModels() (captain) / CE_RenderWithViewmodels() (players) in mp_o2_introimc.nut
function CBuddies_O2IMCRenderWithViewModels( npc )
{
	if ( Flag( "IMC_deletedDPs" ) )
		return

	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )
	FlagEnd( "IMC_deletedDPs" )

	OnThreadEnd( function() : ( npc )
	{
		if ( !IsValid( npc ) )
			return

		npc.RenderWithViewModels( false )
		npc.kv.VisibilityFlags = 7	// all can see
	} )

	FlagWait( "RenderWithViewModelsNow" )

	npc.SetTeam( TEAM_IMC )
	npc.RenderWithViewModels( true )
	npc.kv.VisibilityFlags = 2	// only friendlies can see this

	FlagWaitClear( "RenderWithViewModelsNow" )
}

function CBuddies_SkyScaleDefault( npc )
{
	npc.LerpSkyScale( SKYSCALE_DEFAULT, 1.0 )
}

// Per-map *_ACTOR sky scales, copied from what each map does for its own scripted ship actors:
//   mp_colony: IntroMilitiaHeroes / IntroIMCHeroes (constant for the whole ride)
//   mp_o2 MCOR: MCORHerosEventCrashCommon (after the warp, then the door-open scale when the ramp opens)
//   mp_o2 IMC: DropPodAIPart1-4 (below)
// Other maps (corporate, boneyard, relic, ...) can be added the same way if their buddies look off.
function CBuddies_ActorSkyScale( npc, ref )
{
	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )
	ref.EndSignal( "OnDestroy" )

	local team = npc.GetTeam()

	switch ( GetMapName() )
	{
		case "mp_colony":
			npc.LerpSkyScale( team == TEAM_IMC ? SKYSCALE_COLONY_IMC_ACTOR : SKYSCALE_COLONY_MCOR_ACTOR, 0.01 )
			break

		case "mp_o2":
			if ( team == TEAM_IMC )
			{
				CBuddies_O2IMCSkyScale( npc, ref )
			}
			else
			{
				FlagWait( "MilitiaWarped" )
				npc.LerpSkyScale( SKYSCALE_O2_MCOR_ACTOR, 0.01 )

				ref.WaitSignal( "sRampOpen" )
				npc.LerpSkyScale( SKYSCALE_O2_DOOROPEN_MCOR_ACTOR, 1.0 )
			}
			break
	}
}

// O2 IMC pod occupants: same curve as DropPodAIPart1-4 / CE_PlayerSkyScaleO2*IMC in mp_o2_introimc.nut
function CBuddies_O2IMCSkyScale( npc, pod )
{
	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )
	pod.EndSignal( "OnDestroy" )

	pod.WaitSignal( "sRampClose" )
	npc.LerpSkyScale( SKYSCALE_O2_DOORCLOSE_IMC_ACTOR, 1 )

	FlagWait( "IMCDropPodsFakeTravel" )	// launch event start
	wait SKYSCALE_EJECT_TIME
	npc.LerpSkyScale( SKYSCALE_O2_EJECT_IMC_ACTOR, 0.2 )

	wait SKYSCALE_O2_FIRE_BUILDUP_TIME - SKYSCALE_EJECT_TIME
	npc.LerpSkyScale( SKYSCALE_O2_FIRE_IMC_ACTOR, 2.0 )

	FlagWait( "IMC_InAtmosphere" )		// hot drop start
	wait 2.0
	npc.LerpSkyScale( SKYSCALE_O2_IMC_ACTOR, 2.0 )

	pod.WaitSignal( "sRampOpen" )
	npc.LerpSkyScale( SKYSCALE_DEFAULT, 1 )
}

// Mirror of WaitForSequenceEnd() in _cinematic.nut (not globalized, so copied)
function CBuddies_WaitForSequenceEnd( sequences, npc, index, ref )
{
	local sequence = sequences[ index ]
	local nextSequence = ( index + 1 < sequences.len() ) ? sequences[ index + 1 ] : null

	if ( sequence.proceduralLength )
	{
		// idles until the ship's "dropship_deploy" notetrack (minus an adjustment)
		if ( !( "proceduralWaitTime" in ref.s ) )
			ref.WaitSignal( "CalculatedWaitTime" )

		local time = ref.s.proceduralWaitTime - Time()
		if ( sequence.proceduralLengthAdjustment )
			time += sequence.proceduralLengthAdjustment

		if ( time > 0 )
			wait time
	}
	else if ( nextSequence && nextSequence.syncWithRef )
	{
		// next sequence waits for the ship, so don't wait on this one
		if ( index == 0 )
			wait 0
	}
	else
	{
		npc.WaittillAnimDone()
	}
}

// Once every buddy is released and the match is live, give the group a frontline assault
function CBuddies_SendToFrontline( buddies, squad )
{
	while ( GetGameState() < eGameState.Playing )
		wait 0.5

	local giveUp = Time() + CBUDDIES_MAX_HOLD + 30
	while ( Time() < giveUp )
	{
		local holding = false
		foreach ( npc in buddies )
		{
			if ( Buddies_IsAlive( npc ) && !( "cbuddyReleased" in npc.s ) )
				holding = true
		}
		if ( !holding )
			break
		wait 0.5
	}
	wait 0.1

	ArrayRemoveInvalid( buddies )
	if ( buddies.len() == 0 )
		return

	printt( "CBuddies: frontline assault on " + GetMapName() + ", game state " + GetGameState() + ", time " + Time() )

	local members = GetNPCArrayBySquad( squad.name )
	if ( members.len() > 0 && members.len() <= 4 )
		ScriptedSquadAssault( members, squad.index )
	else
		SquadAssaultFrontline( buddies, squad.index )
}

// ---------------------------------------------------------------------------------------------
// ANGEL CITY (no cinematic slots there; mp_angel_city.nut calls these two functions)
// ---------------------------------------------------------------------------------------------

// IMC: called from DropshipIntro() once per ship. firstSeat = number of humans already on that ship.
function CBuddies_AngelCityShip( ship, team, firstSeat, anim, initialTime )
{

	local count = min( 4 - firstSeat, CBUDDIES_PER_GROUP[ ( anim == "dropship_angelcity_flyin_imc_R" ) ? 1 : 0 ] )
	if ( count <= 0 )
		return

	local seatAnims = [
		"Militia_flyinB_exit_playerA",
		"Militia_flyinB_exit_playerB",
		"Militia_flyinB_exit_playerC",
		"Militia_flyinB_exit_playerD"
	]

	local squad = CBuddies_NewSquad( team )
	local buddies = []
	for ( local i = 0; i < count; i++ )
	{
		// same shape as a cinematic-slot sequence, so CBuddies_Ride can play it
		local sequence = {
			thirdPersonAnim = seatAnims[ firstSeat + i ],
			attachment = "ORIGIN",
			syncWithRef = false,
			syncWithRefSignal = null,
			teleport = true,
			proceduralLength = false,
			proceduralLengthAdjustment = null,
			initialTime = initialTime
		}

		local npc = CBuddies_SpawnPilot( team, squad, ship.GetOrigin(), ship.GetAngles() )
		buddies.append( npc )
		thread CBuddies_Ride( npc, ship, [ sequence ] )
	}

	thread CBuddies_SendToFrontline( buddies, squad )
}

// MILITIA: players start on the ground, so there is nothing to ride.
function CBuddies_AngelCityGround( team )
{
	thread CBuddies_GroundGroup( team, [ "IMC_IntroDone", "IntroDone" ] )
}

// Buddies stand around the first human in the idle pose and hold until one of releaseFlags is set
// ---- WHEN GROUND BUDDIES ARE RELEASED -------------------------------------------------------------------------
// Ground buddies hold until the rule below says go, then CBuddies_SendToFrontline (which itself never goes before
// the match is Playing) sends them to the frontline. Add a map to the switch to change its timing.
//   mode "flags"   - once any flag in rule.flags is set (the map's own intro-done flags; the default)
//   mode "playing" - once the game state is Playing (when ground-spawned humans get their weapons)
//   mode "time"    - this many seconds after the buddies spawned (rule.delay)
//   rule.delay     - extra seconds on top of whichever mode
function CBuddies_GroundReleaseRule( defaultFlags )
{
	local rule = { mode = "flags", flags = defaultFlags, delay = 0.0 }

	switch ( GetMapName() )
	{
		case "mp_airbase":
			rule.mode = "playing"
			break

		case "mp_angel_city":
			// keeps the flags CBuddies_AngelCityGround passes in
			break
	}

	return rule
}

function CBuddies_GroundReleaseReached( rule )
{
	switch ( rule.mode )
	{
		case "playing":
			return GetGameState() >= eGameState.Playing

		case "time":
			return true	// rule.delay is the whole wait
	}

	foreach ( flag in rule.flags )
	{
		if ( Flag( flag ) )
			return true
	}
	return false
}

// ---- WHERE GROUND BUDDIES SPAWN -------------------------------------------------------------------------------
// Candidate spots around the human (right, left, behind, then further out). Each is hull-traced from the human so a
// spot behind a wall is not used: fully clear spots first, then whatever is left pulled back in front of the wall.
function CBuddies_FindGroundSpots( human, count )
{
	local origin = human.GetOrigin()
	local angles = human.GetAngles()
	local right = angles.AnglesToRight()
	local forward = angles.AnglesToForward()

	local candidates = [
		right * 72,
		right * -72,
		forward * -96,
		right * 72 + forward * -90,
		right * -72 + forward * -90,
		forward * -160,
		right * 140,
		right * -140
	]

	local mins = human.GetPlayerMins()
	local maxs = human.GetPlayerMaxs()
	local start = origin + Vector( 0, 0, 4 )

	local clear = []
	local partial = []
	foreach ( offset in candidates )
	{
		local result = TraceHull( start, origin + offset + Vector( 0, 0, 4 ), mins, maxs, human, TRACE_MASK_PLAYERSOLID_BRUSHONLY, TRACE_COLLISION_GROUP_PLAYER )

		if ( result.fraction >= 0.99 )
			clear.append( origin + offset )
		else if ( result.fraction > 0.3 )
			partial.append( result.endPos - Vector( 0, 0, 4 ) )	// stopped by a wall: the last free point before it
	}

	local spots = []
	foreach ( list in [ clear, partial ] )
	{
		foreach ( spot in list )
		{
			if ( spots.len() >= count )
				break

			// keep buddies out of each other
			local tooClose = false
			foreach ( other in spots )
			{
				if ( Distance( spot, other ) < 48 )
					tooClose = true
			}

			if ( !tooClose )
				spots.append( spot )
		}
	}

	// last resort: right on the human (the NPCs push apart), never inside a wall
	while ( spots.len() < count )
		spots.append( origin )

	return spots
}

function CBuddies_GroundGroup( team, releaseFlags )
{
	// the human may still be respawning
	local human = null
	for ( local i = 0; i < 30 && human == null; i++ )
	{
		foreach ( p in GetPlayerArrayOfTeam( team ) )
		{
			if ( !p.IsBot() && IsAlive( p ) )
			{
				human = p
				break
			}
		}
		if ( human == null )
			wait 0.1
	}
	if ( human == null )
		return

	local angles = human.GetAngles()
	local spots = CBuddies_FindGroundSpots( human, min( 3, CBUDDIES_PER_GROUP[ 0 ] ) )
	local rule = CBuddies_GroundReleaseRule( releaseFlags )

	local squad = CBuddies_NewSquad( team )
	local buddies = []
	foreach ( i, spot in spots )
	{
		local npc = CBuddies_SpawnPilot( team, squad, spot, angles )
		buddies.append( npc )
		thread CBuddies_GroundHold( npc, i, rule )
	}

	thread CBuddies_SendToFrontline( buddies, squad )
}

function CBuddies_GroundHold( npc, index, rule )
{
	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )

	OnThreadEnd( function() : ( npc ) { CBuddies_Release( npc ) } )

	// No scripted anim here: a one-off briefing anim left them frozen like statues. The NPC's own idle keeps
	// playing, and with Assault and Follow off (as the game does for pilots waiting on a Titan) it stays put.
	npc.DisableBehavior( "Assault" )
	npc.DisableBehavior( "Follow" )
	npc.s.cbuddyFollowOff <- true
	npc.SetInvulnerable()
	npc.SetNoTarget( true )
	npc.Show()

	local giveUp = Time() + CBUDDIES_MAX_HOLD
	local reachedAt = null
	while ( Time() < giveUp )
	{
		if ( reachedAt == null && CBuddies_GroundReleaseReached( rule ) )
			reachedAt = Time()

		if ( reachedAt != null && Time() >= reachedAt + rule.delay )
			break

		wait 0.1
	}

	printt( "CBuddies: ground buddy released on " + GetMapName() + ", mode " + rule.mode + ", game state " + GetGameState() + ", time " + Time() )
}

// must stay last: every function above has to exist before the init thread starts
thread CBuddies_Init()
