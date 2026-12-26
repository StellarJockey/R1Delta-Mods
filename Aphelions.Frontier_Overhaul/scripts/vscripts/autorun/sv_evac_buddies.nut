// Evac buddies: reskinned NPC Pilots on the evacuating team run to the evac dropship and ride it out.

const EVACBUDDIES_BOARD_RADIUS = 450	// horizontal distance from the evac node
const EVACBUDDIES_BOARD_HEIGHT = 600	// vertical tolerance, for Pilots stuck just under the ship
const EVACBUDDIES_DISEMBARK_RADIUS = 800	// Titan Pilots get out this close to the evac point
const EVACBUDDIES_SEATS = "HGFEDCBA"	// the players' "rescueRamp" seats (_cinematic_anims.nut), filled from the far end

// Picks up every reskinned Pilot on the evac team, and tells _evac.nut whether any are still on the way
function EvacBuddies_Think()
{
	while ( !( "evacTeam" in level ) )
		wait 1.0

	while ( true )
	{
		wait 0.5

		local pending = false
		if ( GetGameState() == eGameState.Epilogue && level.evacTeam != null && level.evacNode )
		{
			foreach ( team in [ TEAM_IMC, TEAM_MILITIA ] )
			{
				foreach ( npc in GetNPCArrayEx( "npc_soldier", team, Vector( 0, 0, 0 ), -1 ) )
				{
					if ( !IsAlive( npc ) || "isHologram" in npc.s || !IsReskinnedPilot( npc ) )
						continue

					if ( !( "evacBuddy" in npc.s ) )	// only start one thread per NPC
					{
						npc.s.evacBuddy <- true
						if ( team == level.evacTeam )
							thread EvacBuddies_Run( npc )
						else
							thread Evac_Intercept( npc )
					}

					if ( team == level.evacTeam && !( "evacAboard" in npc.s ) )
						pending = true
				}

				foreach ( titan in GetNPCArrayEx( "npc_titan", team, Vector( 0, 0, 0 ), -1 ) )
				{
					if ( !IsAlive( titan ) )
						continue
					// a Pilot still inside a Titan is still on the way
					if ( team == level.evacTeam && "pilotInfo" in titan.s && TitanHasPilotInTitan( titan ) )
						pending = true
					if ( "evacBuddy" in titan.s )
						continue
					if ( !( "isFO_Titan" in titan.s ) && !( "pilotIsNPCCaptain" in titan.s ) )
						continue

					titan.s.evacBuddy <- true
					thread Evac_Intercept( titan )
				}
			}
		}
		level.evacBuddiesPending <- pending
	}
}

// Run to the evac point, then board once the ship is waiting
function EvacBuddies_Run( npc )
{
	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )

	npc.s.cbuddyHeld <- true	// NPCPilotRoamThink already leaves held Pilots alone

	local evacOrigin = level.evacNode.GetOrigin()
	local dest = evacOrigin
	local node = GetNearestNodeToPos( evacOrigin )
	if ( node != null && node >= 0 )
		dest = GetNodePos( node, HULL_HUMAN )

	local assaultEnt = CreateStrictAssaultEnt( dest, null, 64 )

	OnThreadEnd( function() : ( assaultEnt )
	{
		if ( IsValid( assaultEnt ) )
			assaultEnt.Kill()
	})

	while ( !Flag( "EvacShipLeave" ) )
	{
		local delta = npc.GetOrigin() - evacOrigin
		local atEvac = delta.x * delta.x + delta.y * delta.y < EVACBUDDIES_BOARD_RADIUS * EVACBUDDIES_BOARD_RADIUS
			&& fabs( delta.z ) < EVACBUDDIES_BOARD_HEIGHT

		local ship = level.dropship
		if ( npc.GetTeam() == level.evacTeam && atEvac && Flag( "EvacShipArrive" ) && IsValid( ship ) && IsAlive( ship ) && !npc.ContextAction_IsActive() )
		{
			thread EvacBuddies_Board( npc, ship )
			return
		}
		if ( npc.GetTeam() == level.evacTeam )
			npc.AssaultPointEnt( assaultEnt )
		else
			SendAIToAssaultPoint( npc, dest, null, 512 )	// should leave them freer to fight
		wait 1.0
	}
	npc.s.cbuddyHeld <- false
}


// Enemy Pilots, and Titans from both teams, move on the evac point
function Evac_Intercept( npc )
{
	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )

	npc.s.cbuddyHeld <- true

	local isTitan = npc.IsTitan()
	local dest = level.evacNode.GetOrigin()
	local node = GetNearestNodeToPos( dest )
	if ( node != null && node >= 0 )
		dest = GetNodePos( node, isTitan ? HULL_TITAN : HULL_HUMAN )

	while ( !Flag( "EvacShipLeave" ) )
	{
		// a Titan still dropping in or kneeling for its Pilot can't take orders yet:
		// SendAIToAssaultPoint's Anim_Stop would freeze it in mid-air
		if ( isTitan && !NPCTitanIsStanding( npc ) )
		{
			wait 0.5
			continue
		}

		if ( "isFO_Titan" in npc.s && Distance( npc.GetOrigin(), dest ) < EVACBUDDIES_DISEMBARK_RADIUS )
			waitthread NPCPilotDisembarkTitan( npc )

		SendAIToAssaultPoint( npc, dest, null, isTitan ? 512 : 256 )
		wait 3.0
	}

	npc.s.cbuddyHeld <- false
}

// Take a seat, and die with the ship if it gets shot down
function EvacBuddies_Board( npc, ship )
{
	if ( !( "evacBuddySeats" in ship.s ) )
		ship.s.evacBuddySeats <- 0
	local seat = ship.s.evacBuddySeats++
	npc.s.evacAboard <- true

	// no seat left: just count them as aboard
	if ( seat >= EVACBUDDIES_SEATS.len() )
	{
		npc.Destroy()
		return
	}

	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )
	ship.EndSignal( "OnDestroy" )

	if ( "tacAbility" in npc.s )
		delete npc.s.tacAbility	// no cover shields or relocating while riding

	// same setup as the intro ride
	npc.DisableBehavior( "Assault" )
	npc.SetInvulnerable()
	npc.SetNoTarget( true )
	npc.ContextAction_SetBusy()
	npc.SetParent( ship, "RESCUE" )
	npc.MarkAsNonMovingAttachment()

	thread EvacBuddies_Ride( npc, ship, seat )

	ship.WaitSignal( "OnDeath" )
	npc.ClearInvulnerable()
	npc.Die()
}

function EvacBuddies_Ride( npc, ship, seat )
{
	npc.EndSignal( "OnDeath" )
	npc.EndSignal( "OnDestroy" )
	ship.EndSignal( "OnDeath" )
	ship.EndSignal( "OnDestroy" )

	local letter = EVACBUDDIES_SEATS.slice( seat, seat + 1 )

	// climb aboard, then hold the crouched idle, same as the players
	waitthread PlayAnim( npc, "pt_e3_rescue_side_embark_" + letter, ship, "RESCUE", 0.75 )

	while ( true )
	{
		waitthread PlayAnim( npc, "pt_e3_rescue_side_idle_" + letter, ship, "RESCUE" )
		WaitFrame()
	}
}

thread EvacBuddies_Think()
