//=========================================================
// MP ai soldier FO
//
//=========================================================

PrecacheModel( IMC_SPECTRE_MODEL )
PrecacheModel( MILITIA_SPECTRE_MODEL )
PrecacheModel( NEUTRAL_SPECTRE_MODEL )
PrecacheModel( SNIPER_SPECTRE_MODEL )
PrecacheModel( SUICIDE_SPECTRE_MODEL )
PrecacheSprite( "sprites/glow_05.vmt" )
FlagInit( "disable_npcs" )
FlagInit( "Disable_IMC" )
FlagInit( "Disable_MILITIA" )
FlagInit( "Disable_SPECTRE" )
FlagSet("Disable_SPECTRE")

IncludeFile( "mp/_sniper_spectres" )
IncludeFile( "mp/_suicide_spectres" )
IncludeFile( "mp/_ai_npc_pilots" )

const RPG_USE_RARE = 0
const RPG_USE_SOMETIMES = 1
const RPG_USE_ALWAYS = 2

const STANDARDGOALRADIUS = 100

const AI_SPECTRE_ACCURACY_DEFAULT = 1.0
const AI_SOLDIER_ACCURACY_DEFAULT = 0.6 
const AI_CAPTAIN_ACCURACY_DEFAULT = 1.0
const AI_PILOT_ACCURACY_DEFAULT   = 2.0

const AI_SPECTRE_PROFICIENCY_DEFAULT = 2
const AI_SOLDIER_PROFICIENCY_DEFAULT = 2
const AI_CAPTAIN_PROFICIENCY_DEFAULT = 2.5
const AI_PILOT_PROFICIENCY_DEFAULT   = 2.5

const CAPTAIN_NAME_FREQUENCY = 0.35

COOP_AT_WEAPON_RATES <- {}
COOP_AT_WEAPON_RATES[ "mp_weapon_rocket_launcher" ] <- 0.5
COOP_AT_WEAPON_RATES[ "mp_weapon_smr" ] <- 0.4
COOP_AT_WEAPON_RATES[ "mp_weapon_mgl" ] <- 0.1

PILOT_AT_WEAPON_RATES <- {}
PILOT_AT_WEAPON_RATES[ "mp_weapon_rocket_launcher" ] <- 0.35
PILOT_AT_WEAPON_RATES[ "mp_weapon_smr" ] <- 0.25
PILOT_AT_WEAPON_RATES[ "mp_weapon_mgl" ] <- 0.2
PILOT_AT_WEAPON_RATES[ "mp_weapon_defender" ] <- 0.2

const SPECTRE_GRENADE_OUT = "diag_spectre_gs_GrenadeOut_01_1"

function main()
{
	PrecacheModel( TEAM_IMC_GRUNT_MDL )
	PrecacheModel( TEAM_IMC_ROCKET_GRUNT_MDL )
	PrecacheModel( TEAM_IMC_CAPTAIN_MDL )
	PrecacheModel( TEAM_MILITIA_GRUNT_MDL )
	PrecacheModel( TEAM_MILITIA_ROCKET_GRUNT_MDL )
	PrecacheModel( TEAM_MILITIA_CAPTAIN_MDL )

	Globalize( GruntPod_Launch )
	Globalize( GruntPod_LaunchHunters )
	Globalize( GruntPod_LaunchToPoint )
	Globalize( SpectrePod_Launch )
	Globalize( SpectrePod_LaunchFollowers )
	Globalize( SpectreSquadFollowPlayer )
	Globalize( GetUniqueTeamId )
	Globalize( MakeSquadName )
	Globalize( GetPlayerSpectreSquadName )
	Globalize( SpawnSpectre )
	Globalize( SpawnGrunt )
	Globalize( SpawnGruntPropDynamic )
	Globalize( SpawnGruntLight )
	Globalize( disable_npcs )
	Globalize( Disable_IMC )
	Globalize( Disable_MILITIA )
	Globalize( Disable_SPECTRE )
	Globalize( ShouldSpawnSpectre )
	Globalize( CommonInit )
	Globalize( CommonDeath )
	Globalize( DisableRockets )
	Globalize( LaunchDropPodToGround )
	Globalize( GuyPathfindingFailsafe )
	Globalize( CreateGruntDropPod )
	Globalize( SpawnDropPodInhabitants )
	Globalize( UpdateEnemyMemoryDumpAndIncreaseMaxEnemyDist )
	Globalize( SpectreEyeGlow )
	Globalize( CreateGrunt )
	Globalize( SetupSoldierForRPGs )
	Globalize( IsNPCSpawningEnabled )
	Globalize( SetGruntTitleFromTeam )
	Globalize( EnemyChanged_Standard )
	Globalize( EnemyChanged_Rocket )
	Globalize( ResetNPCs )
	Globalize( IsGruntCaptain )

	Globalize( Spawn_GruntSquad )
	Globalize( Spawn_SpectreSquad )

	Globalize( onlyimc )		// debug
	Globalize( onlymilitia )    // debug

	Globalize( GotoOrigin )
	Globalize( AssaultOrigin )
	Globalize( SquadGotoOrigin )
	Globalize( SquadAssaultOrigin )
	Globalize( CreateStrictAssaultEnt )

	Globalize( SetGlobalNPCHealth ) //debug

	level.onlySpawn <- null

	level.defaultTeamSquads <- {}
	level.defaultTeamSquads[TEAM_IMC] <- []
	level.defaultTeamSquads[TEAM_MILITIA] <- []

	// used to control who can switch to rockets
	level.teamTrackRPGUsage <- {}
	level.teamTrackRPGUsage[ TEAM_IMC ] <- 0
	level.teamTrackRPGUsage[ TEAM_MILITIA ] <- 0
	for ( local i = TEAM_SPECTRE; i < TEAM_COUNT; ++i ) // the Survival teams
	{
		level.defaultTeamSquads[ i ] <- []
		level.teamTrackRPGUsage[ i ] <- 0
	}

	level.spectreSpawnStyle <- eSpectreSpawnStyle.MORE_FOR_ENEMY_TITANS

	FlagInit( "AllSpectre" )
	FlagInit( "AllSpectreIMC" )
	FlagInit( "AllSpectreMilitia" )
	FlagInit( "NoSpectreIMC" )
	FlagInit( "NoSpectreMilitia" )

	AddCallback_OnClientConnecting( AiSoldiers_InitPlayer )
	AddDeathCallback( "npc_spectre", CommonDeath )
	AddDeathCallback( "npc_soldier", CommonDeath )
	if ( GameRules.GetGameMode() != COOPERATIVE )
	{
		AddSpawnCallback("npc_soldier", CoopTD_OnSoldierOrSpectreSpawn)
		AddSpawnCallback("npc_spectre", CoopTD_OnSoldierOrSpectreSpawn)
		AddSpawnCallback("npc_spectre", CoopTD_EnableSpectreRodeo)
	}

	Globalize( ClientCommand_SpawnViewGrunt )
	Globalize( ClientCommand_SpawnViewCaptainGrunt )
	Globalize( ClientCommand_SpawnViewShieldGrunt )
	Globalize( ClientCommand_SpawnViewSpectre )
	Globalize( ClientCommand_SpawnViewShieldSpectre )

	Globalize( ClientCommand_SpawnViewSuicideSpectre )
	Globalize( ClientCommand_SpawnViewSniperSpectre )

	Globalize( SpawnViewMinion )

//	if ( GetDeveloperLevel() > 0 )
	{
		AddClientCommandCallback( "SpawnViewGrunt", ClientCommand_SpawnViewGrunt )
		AddClientCommandCallback( "SpawnViewCaptainGrunt", ClientCommand_SpawnViewCaptainGrunt )
		AddClientCommandCallback( "SpawnViewShieldGrunt", ClientCommand_SpawnViewShieldGrunt )

		AddClientCommandCallback( "SpawnViewSpectre", ClientCommand_SpawnViewSpectre )
		AddClientCommandCallback( "SpawnViewShieldSpectre", ClientCommand_SpawnViewShieldSpectre )

		AddClientCommandCallback( "SpawnViewSuicideSpectre", ClientCommand_SpawnViewSuicideSpectre )
		AddClientCommandCallback( "SpawnViewSniperSpectre", ClientCommand_SpawnViewSniperSpectre )

		AddClientCommandCallback( "spawnviewgrunt", ClientCommand_SpawnViewGrunt )
		AddClientCommandCallback( "spawnviewcaptaingrunt", ClientCommand_SpawnViewCaptainGrunt )
		AddClientCommandCallback( "spawnviewshieldgrunt", ClientCommand_SpawnViewShieldGrunt )

		AddClientCommandCallback( "spawnviewspectre", ClientCommand_SpawnViewSpectre )
		AddClientCommandCallback( "spawnviewshieldspectre", ClientCommand_SpawnViewShieldSpectre )

		AddClientCommandCallback( "spawnviewsuicidespectre", ClientCommand_SpawnViewSuicideSpectre )
		AddClientCommandCallback( "spawnviewsniperspectre", ClientCommand_SpawnViewSniperSpectre )
	}

	// InitCaptainNames()

	RegisterSignal("Stop_SimulateGrenadeThink")
}


function ClientCommand_SpawnViewGrunt( player, ... )
{
	if ( !GetConVarBool( "sv_cheats" ) )
		return true

	local team = GetOtherTeam( player )
	if ( vargc > 0 )
		team = vargv[0]

	SpawnViewMinion( player, team, SpawnGrunt )
	return true
}

function ClientCommand_SpawnViewShieldGrunt( player, ... )
{
	if ( !GetConVarBool( "sv_cheats" ) )
		return true

	local team = GetOtherTeam( player )
	if ( vargc > 0 )
		team = vargv[0]

	SpawnViewMinion( player, team, SpawnBubbleShieldGrunt_Signal )
	return true
}

function ClientCommand_SpawnViewCaptainGrunt( player, ... )
{
	if ( !GetConVarBool( "sv_cheats" ) )
		return true

	local team = GetOtherTeam( player )
	if ( vargc > 0 )
		team = vargv[0]

	SpawnViewMinion( player, team, SpawnGruntCaptain )
	return true
}

function ClientCommand_SpawnViewSpectre( player, ... )
{
	if ( !GetConVarBool( "sv_cheats" ) )
		return true

	local team = GetOtherTeam( player )
	if ( vargc > 0 )
		team = vargv[0]

	SpawnViewMinion( player, team, SpawnSpectre )
	return true
}

function ClientCommand_SpawnViewShieldSpectre( player, ... )
{
	if ( !GetConVarBool( "sv_cheats" ) )
		return true

	local team = GetOtherTeam( player )
	if ( vargc > 0 )
		team = vargv[0]

	SpawnViewMinion( player, team, SpawnBubbleShieldSpectre_Signal )
	return true
}

function ClientCommand_SpawnViewSuicideSpectre( player, ... )
{
	if ( !GetConVarBool( "sv_cheats" ) )
		return true

	local team = GetOtherTeam( player )
	if ( vargc > 0 )
		team = vargv[0]

	SpawnViewMinion( player, team, SpawnSuicideSpectre )
	return true
}

function ClientCommand_SpawnViewSniperSpectre( player, ... )
{
	if ( !GetConVarBool( "sv_cheats" ) )
		return true

	local team = GetOtherTeam( player )
	if ( vargc > 0 )
		team = vargv[0]

	SpawnViewMinion( player, team, SpawnSniperSpectre )
	return true
}

function SpawnViewMinion( player, team, spawnFunc )
{
	local origin = player.EyePosition()
	local angles = player.EyeAngles()
	local forward = angles.AnglesToForward()
	local result = TraceLine( origin, origin + forward * 2000, player )
	angles.x = 0
	angles.z = 0

	spawnFunc( team, "squad" + team + RandomInt(100), result.endPos, angles )

	return true
}

function GetFreeSquadName( team )
{
	foreach ( squadName in level.defaultTeamSquads[team] )
	{
		if ( GetNPCSquadSize( squadName ) )
			continue

		return squadName
	}

	local teamStr
	if ( team == TEAM_IMC )
		teamStr = "imc"
	else
		teamStr = "militia"

	local squadName = "squad_" + teamStr + "_" + GetUniqueTeamId( team )

	level.defaultTeamSquads[team].append( squadName )

	return squadName
}

// debug commands
function onlyimc()
{
	level.onlySpawn = TEAM_IMC
	printt( "Only spawning IMC AI" )
}

// debug commands
function onlymilitia()
{
	level.onlySpawn = TEAM_MILITIA
	printt( "Only spawning Militia AI" )
}

//////////////////////////////////////////////////////////
function AiSoldiers_InitPlayer( player )
{
	player.s.next_ai_callout_time <- -1

	local squadName = GetPlayerSpectreSquadName( player )
	player.s.spectreSquad <- squadName
}

//////////////////////////////////////////////////////////
function MakeSquadName( team, index )
{
	local teamStr

	if ( team == TEAM_IMC )
		teamStr = "imc"
	else
		teamStr = "militia"

	return "squad_" + teamStr + index
}


//////////////////////////////////////////////////////////
function GruntPod_Launch( team, squadName, spawnpoint, spawnFunc )
{
	spawnpoint.s.inUse = true
	local dropPod = LaunchDropPodToGround( team, spawnpoint.GetOrigin(), spawnpoint.GetAngles() )
	spawnpoint.s.inUse = false

	SpawnDropPodInhabitants( dropPod, team, squadName, spawnFunc )
}

//////////////////////////////////////////////////////////
function GruntPod_LaunchToPoint( team, squadName, point, angles, spawnFunc )
{
	local dropPod = LaunchDropPodToGround( team, point, angles )
	return SpawnDropPodInhabitants( dropPod, team, squadName, spawnFunc )
}

//////////////////////////////////////////////////////////
function LaunchDropPodToGround( team, origin, angles )
{
	local dropPod = CreateGruntDropPod()
	dropPod.SetTeam( team )

	// cant play animation on a newly spawned droppod
	waitthread LaunchAnimDropPod( dropPod, "pod_testpath", origin, angles )
	return dropPod
}

//////////////////////////////////////////////////////////
function SpawnDropPodInhabitants( dropPod, team, squadName, spawnFunc )
{
	return SpawnGrunts( dropPod, team, squadName, spawnFunc )
}

//////////////////////////////////////////////////////////
function GruntPod_LaunchHunters( team, squadName, spawnpoint, spawnFunc )
{
	// doesn't seem to be used except by im_fuel_extract.nut
	if ( level.onlySpawn != null )
		team = level.onlySpawn

	GruntPod_Launch( team, squadName, spawnpoint, spawnFunc )

	if ( IsNPCSpawningEnabled() )
	{
		wait 0.5

		local gruntArray = GetNPCArrayBySquad( squadName )

		//SquadAssaultEnemySpawn( gruntArray )
		if ( Flag( "FrontlineInitiated" ) )
		{
			local squadIndex = GetIndexSmallestSquad( team )
			SquadAssaultFrontline( gruntArray, squadIndex )
		}
	}
}

//////////////////////////////////////////////////////////
function SpectrePod_Launch( team, squadName, spawnpoint )
{
	GruntPod_Launch( team, squadName, spawnpoint, SpawnSpectre )
}


//////////////////////////////////////////////////////////
function SpectreSquadFollowPlayer( player, squadName )
{
	// hack; defensive check because "GetNPCArrayBySquad" give a script error if the squadname doesn't exist
	if ( !GetNPCSquadSize( squadName ) )
		return

	local spectreArray = GetNPCArrayBySquad( squadName )
	local freeFollowerSlots = 3
	local overflow = []

	foreach ( spectre in spectreArray )
	{
		if ( freeFollowerSlots )
		{
			SpectreFollow( spectre, player )
			freeFollowerSlots--
		}
		else
		{
			overflow.append( spectre )
		}
	}

	if ( overflow.len() > 0 )
	{
		if ( Flag( "FrontlineInitiated" ) )
		{
			local team = player.GetTeam()
			local squadIndex = GetIndexSmallestSquad( team )
			SquadAssaultFrontline( overflow, squadIndex )
		}
		//SquadAssaultEnemySpawn( overflow )
	}
}


//////////////////////////////////////////////////////////
function SpectrePod_LaunchFollowers( player, spawnpoint )
{
	local squadName = GetPlayerSpectreSquadName( player )

	GruntPod_Launch( player.GetTeam(), squadName, spawnpoint, SpawnSpectre )

	player.EndSignal( "OnDeath" )
	player.EndSignal( "Disconnected" )

	// hack; GetNPCArrayBySquad fails when called immediately after spawn
	wait 0

	SpectreSquadFollowPlayer( player, squadName )
}


//////////////////////////////////////////////////////////
function GruntMoverDropPodImpact( pod )
{
	pod.EndSignal( "OnDestroy" )

	pod.WaitSignal( "OnImpact" )

	local origin = pod.GetOrigin()
	local angles = pod.GetAngles()

	pod.SetOrigin( origin + Vector( 0, 0, 12 ) )
	pod.SetVelocity( Vector( 0, 0, 0 ) )
	pod.SetAngles( Vector( 0, angles.y, 0 ) )
}

//////////////////////////////////////////////////////////
function CreateGruntDropPod()
{
	local dropPod

	dropPod = CreatePropDynamic( DROPPOD_MODEL )	// model is set in InitFireteamDropPod()
	InitFireteamDropPod( dropPod )

	return dropPod
}


//////////////////////////////////////////////////////////
function CreateGrunt( team, model, weapon, alert = true, captain = false )
{
	local npc_soldier
	local alertVal = alert ? 1 : 0

	npc_soldier = CreateEntity( "npc_soldier" )
	npc_soldier.kv.spawnflags = 131072 | 512 | 4 // don't drop grenade, fall to ground, fade corpse
	npc_soldier.kv.AccuracyMultiplier = AI_SOLDIER_ACCURACY_DEFAULT
	npc_soldier.kv.alwaysalert = alertVal
	npc_soldier.kv.reactChance = 20
	npc_soldier.kv.reactFriendlyChance = 100
	npc_soldier.kv.health = 160 // 120
	npc_soldier.kv.max_health = 160 // 120
	npc_soldier.kv.physdamagescale = 1.0
	npc_soldier.kv.WeaponProficiency = AI_SOLDIER_PROFICIENCY_DEFAULT
	npc_soldier.kv.NumGrenades = 0
	npc_soldier.kv.teamnumber = team
	npc_soldier.kv.additionalequipment = weapon

	//npc_soldier.SetNameVisibleToEnemy( false )

	npc_soldier.SetModel( model )
	SetGruntTitleFromTeam( npc_soldier, team, captain )
	RandomizeHead( npc_soldier )

	if ( alert )
		npc_soldier.SetDefaultSchedule( "SCHED_ALERT_SCAN" )

	return npc_soldier
}

function SetGruntTitleFromTeam( grunt, team, captain = false )
{

	local captainRanks = [ "Captain", "Captain", "Captain", "Captain",
		"Lance Cpl.", "Cpl.", "Cpl.", "Sgt.", "Sgt.", 
    	"Staff Sgt.", "Gunnery Sgt.", "2nd Lt.", "1st Lt.",
	]
	local rank = Random( captainRanks )
	local captainName = ""
	
	if ( team == TEAM_IMC )
	{
		captainName = GetRandomCaptainName( team )
		local title = rank + " " + captainName
		if ( captain )
		{
			grunt.SetTitle( title )
			grunt.SetName( title )
		}
		else
			grunt.SetTitle( "#NPC_GRUNT_IMC" )
	}
	else
	{
		captainName = GetRandomCaptainName( team )
		local title = rank + " " + captainName
		if ( captain )
		{
			grunt.SetTitle( title )
			grunt.SetName( title )
		}
		else
			grunt.SetTitle( "#NPC_GRUNT_MILITIA" )
	}
}

//////////////////////////////////////////////////////////
// common init for grunts and spectres
function CommonInit( npc )
{
	npc.GetNewEnemyFromSound( true )
	npc.StayCloseToSquad( true )
	//npc.SetRevealRadius( FIREATEAM_REVEAL_RADIUS )
	//npc.SetAffectedByShroud( true )
	npc.s.isFireteam <- false

	npc.s.hpAssaultIndex <- 0
	npc.s.hunterEnabled <- false

	npc.SetEngagementDistVsWeak( 0, 1500 )
	npc.SetEngagementDistVsStrong( 250, 1500 )

	npc.s.cpState <- eNPCStateCP.NONE
}

//////////////////////////////////////////////////////////
// common death function for grunts and spectres
function CommonDeath( npc, damageInfo )
{
	if( "assaultPoint" in npc.s )
		npc.s.assaultPoint.Destroy()
}


//////////////////////////////////////////////////////////
function SpawnGrunt( team, squadName, origin, angles, alert = true, weapon = null, hidden = false, captain = false )
{
	team = GetProperTeamValue( team )

	local model = GetGruntModel( team, captain )
	if ( weapon == null )
		weapon = GetGruntWeapon( team )

	local soldier = CreateGrunt( team, model, weapon, alert, captain )

	soldier.SetOrigin( origin )
	soldier.SetAngles( angles )

	//soldier.kv.health = health
	soldier.kv.squadname = squadName

	if ( hidden )
		soldier.Hide()	//may want to hide before spawning to avoid pop in scripted model swaps

	DispatchSpawn( soldier, true )
	ApplyIronsights( soldier, weapon )

	soldier.SetDoFaceAnimations( team == TEAM_MILITIA )

	if ( "isCaptain" in soldier.s )
		soldier.SetAISettings( "fireteam_captain" )
	else
		soldier.SetAISettings( "fireteam_soldier" )	// do this after spawning


	SetupSoldierForRPGs( soldier, team )

	soldier.ConnectOutput( "OnSeeEnemy", OnSoldierSeeEnemy )

	CommonInit( soldier )

	return soldier
}

function SpawnBubbleShieldGrunt( team, squadName, origin, angles)
{
	local grunt = SpawnGrunt( team, squadName, origin, angles )
	CreateBubbleShieldMinion( grunt )
	return grunt
}
Globalize( SpawnBubbleShieldGrunt )

function SpawnBubbleShieldGrunt_Signal( team, squadName, origin, angles)
{
	local grunt = SpawnBubbleShieldGrunt( team, squadName, origin, angles )
	grunt.Signal( "npc_deployed" )
	return grunt
}

function SpawnBubbleShieldSpectre( team, squadName, origin, angles )
{
	local spectre = SpawnSpectre( team, squadName, origin, angles )
	CreateBubbleShieldMinion( spectre )
	return spectre
}
Globalize( SpawnBubbleShieldSpectre )

function SpawnBubbleShieldSpectre_Signal( team, squadName, origin, angles )
{
	local spectre = SpawnBubbleShieldSpectre( team, squadName, origin, angles )
	spectre.Signal( "npc_deployed" )
	return spectre
}

function CreateBubbleShieldMinion( guy )
{
	if ( guy.IsSpectre() )
	{
		guy.SetModel( MODEL_BUBBLESHIELD_SPECTRE )
		guy.SetSubclass( eSubClass.bubbleShieldSpectre )
	}
	else
	{
		if ( guy.GetTeam() == TEAM_MILITIA )
			guy.SetModel( TEAM_MILITIA_CAPTAIN_MDL )
		else
			guy.SetModel( TEAM_IMC_CAPTAIN_MDL )

		guy.SetSubclass( eSubClass.bubbleShieldGrunt )
	}

	guy.SetAlwaysIndoor( true )//gets them to cqb walk instead of run
	guy.SetTitle( "#NPC_BUBBLESHIELD_MINION_TITLE" )

	thread CreateMinionBubbleShield( guy )//delay to give him time to exit the droppod
}
Globalize( CreateBubbleShieldMinion )


function CreateMinionBubbleShield( guy )
{
	guy.EndSignal( "OnDeath" )
	guy.EndSignal( "OnDestroy" )

	guy.WaitSignal( "npc_deployed" )
	guy.SetNPCPriorityOverride( 1 )

	local origin = guy.GetOrigin()
	local angles = guy.GetAngles()
	local degrees = 360 // full sphere

	local vortexSphere = CreateEntity( "vortex_sphere" )
	vortexSphere.kv.spawnflags = 1 //| 2 | 8 // SF_ABSORB_BULLETS | SF_BLOCK_OWNER_WEAPON | SF_ABSORB_CYLINDER
	vortexSphere.kv.enabled = 0
	vortexSphere.kv.radius = MINION_BUBBLE_SHIELD_RADIUS
	vortexSphere.kv.bullet_fov = degrees
	vortexSphere.kv.physics_pull_strength = 25
	vortexSphere.kv.physics_side_dampening = 6
	vortexSphere.kv.physics_fov = degrees
	vortexSphere.kv.physics_max_mass = 2
	vortexSphere.kv.physics_max_size = 6

	vortexSphere.SetAngles( angles ) // viewvec?
	vortexSphere.SetOrigin( origin )
	vortexSphere.SetOwner( guy )
	vortexSphere.SetMaxHealth( 32000 )
	vortexSphere.SetHealth( 32000 )

	DispatchSpawn( vortexSphere, true )
	vortexSphere.Fire( "Enable" )

	// Shield wall fx control point
	local cpoint = CreateEntity( "info_placement_helper" )
	cpoint.SetName( UniqueString( "shield_wall_controlpoint" ) )
	DispatchSpawn( cpoint, false )

	// Shield wall fx
	local particleSystem = CreateEntity( "info_particle_system" )
	particleSystem.kv.start_active = 1
	particleSystem.kv.VisibilityFlags = 7
	particleSystem.kv.effect_name = FX_SPECTRE_BUBBLESHIELD
	particleSystem.SetName( UniqueString() )
	particleSystem.SetOrigin( vortexSphere.GetOrigin() )
	DispatchSpawn( particleSystem, false )

	particleSystem.SetParent( guy, "CHESTFOCUS" )

	particleSystem.s.cpoint 	<- cpoint
	vortexSphere.s.shieldWallFX <- particleSystem

	OnThreadEnd(
		function () : ( vortexSphere, particleSystem )
		{
			if ( IsValid_ThisFrame( particleSystem ) )
			{
				particleSystem.ClearParent()
				particleSystem.Fire( "StopPlayEndCap" )
				particleSystem.Kill( 1.0 )
			}

			if ( IsValid_ThisFrame( vortexSphere ) )
			{
				StopSoundOnEntity( vortexSphere, "BubbleShield_Sustain_Loop" )
				EmitSoundOnEntity( vortexSphere, "BubbleShield_End" )
				vortexSphere.Kill()
			}
		}
	)

	vortexSphere.SetTeam( guy.GetTeam() )
	vortexSphere.SetParent( guy, "CHESTFOCUS" )
	EmitSoundOnEntity( vortexSphere, "BubbleShield_Sustain_Loop" )

	guy.WaitSignal( "OnDeath" )
}
Globalize( CreateMinionBubbleShield )

function IsGruntCaptain( npc )
{
    return ("s" in npc && "isCaptain" in npc.s && npc.s.isCaptain)
}

function SpawnGruntCaptain( team, squadName, origin, angles, alert = true, weapon = null, hidden = false )
{
    local captain = true
    
    local heavyWeapons = [ "mp_weapon_rspn101", "mp_weapon_lmg", "mp_weapon_hemlok", "mp_weapon_g2", ]
    weapon = heavyWeapons[ RandomInt( heavyWeapons.len() ) ]

    local guy = SpawnGrunt( team, squadName, origin, angles, alert, weapon, hidden, captain )

    guy.kv.health = 250
    guy.kv.max_health = 250
    guy.kv.AccuracyMultiplier = AI_CAPTAIN_ACCURACY_DEFAULT
    guy.kv.WeaponProficiency = AI_CAPTAIN_PROFICIENCY_DEFAULT

	if ( "s" in guy && "isPilot" in guy.s )
		guy.s.isPilot <- false
		
	guy.s.isCaptain <- true

    return guy
}


function SpawnGruntPropDynamic( team, squadName, origin, angles, alert = true, weapon = null, hidden = false )
{
	team = GetProperTeamValue( team )

	local model = GetGruntModel( team )
	if ( weapon == null )
		weapon = GetGruntWeapon( team )

	local fadeDist = 10000
	local soldier = CreatePropDynamic( model, origin, angles, 0, fadeDist )
	soldier.SetTeam( team )
	soldier.s.gun <- CreatePropDynamic( GetWeaponModel( weapon ), origin, angles, 0, fadeDist )
	soldier.s.gun.SetParent( soldier, "PROPGUN" )

	if ( hidden )
		soldier.Hide()

	return soldier
}

function GetProperTeamValue( team )
{
	if ( typeof team == "string" )
		team = team.tointeger()

	return team
}

function GetGruntModel( team, captain = false )
{
	local prob = RandomFloat( 0, 1 )

	if ( team == TEAM_IMC )
	{
		if ( captain )
			return TEAM_IMC_CAPTAIN_MDL

		if ( prob < 0.3  )
			return TEAM_IMC_ROCKET_GRUNT_MDL
		else
			return TEAM_IMC_GRUNT_MDL
	}
	else
	{
		if ( captain )
			return TEAM_MILITIA_CAPTAIN_MDL

		if ( prob < 0.3  )
			return TEAM_MILITIA_ROCKET_GRUNT_MDL
		else
			return TEAM_MILITIA_GRUNT_MDL
	}
}

::GRUNT_WEAPON_POOL <- [
	"mp_weapon_rspn101",
    "mp_weapon_rspn101",
    "mp_weapon_hemlok",
    "mp_weapon_lmg",
    "mp_weapon_shotgun",
]

::SPECTRE_WEAPON_POOL <- [
	"mp_weapon_r97",
	"mp_weapon_r97",
	"mp_weapon_rspn101",
	"mp_weapon_car",
	"mp_weapon_hemlok",
	"mp_weapon_volt",
]

function GetGruntWeapon( team ) 
{
    return Random( ::GRUNT_WEAPON_POOL )
}

function GetWeaponModel( weapon )
{
	switch( weapon )
	{
		case "mp_weapon_rspn101":
			return "models/weapons/rspn101/r101_ab_01.mdl"//"models/weapons/rspn101/w_rspn101.mdl" --> this is the one I want to spawn, but I get a vague code error when I try
			break

		default:
			Assert( 0, "weapon: " + weapon + " not handled to return a model" )
			break
	}
}

function SpawnGruntLight( team, squadName, origin, angles, alert = true, weapon = null )
{
	local soldier = SpawnGrunt( team, squadName, origin, angles, alert, weapon )
	local model

	if ( typeof team == "string" )
		team = team.tointeger()

	if ( team == TEAM_IMC )
		model = TEAM_IMC_GRUNT_MDL
	else
	{
		if ( RandomFloat( 0, 1 ) < 0.3  )
			model = TEAM_MILITIA_ROCKET_DRONE_MDL
		else
			model = TEAM_MILITIA_DRONE_MDL
	}

	soldier.SetModel( model )
	soldier.SetEfficientMode( true )
	HideName( soldier )

	//thread DebugDroneCount( soldier )

	return soldier
}

function SetupSoldierForRPGs( soldier, team )
{
	// each AI is 0 1 or 2.
	level.teamTrackRPGUsage[ team ]++
	level.teamTrackRPGUsage[ team ] %= 3

	soldier.s.useRPGPreference <- level.teamTrackRPGUsage[ team ]

	soldier.SetEnemyChangeCallback( "EnemyChanged_Rocket" )
}


function OnSoldierSeeEnemy( guy, enemy, _, _ )
{
	TrySpottedCallout( guy, enemy )
}

function OnSpectreSeeEnemy( guy, enemy, _, _ )
{
	TrySpottedCallout( guy, enemy )
}

//////////////////////////////////////////////////////////
function IsValidRocketTarget( enemy )
{
	if ( enemy.IsTitan() )
		return true

	if ( enemy.IsNPC() )
	{
		if ( enemy.GetAIClass() == "vehicle" || enemy.IsTurret() )
			return true
	}

	return false
}

//////////////////////////////////////////////////////////
function DisableRockets( soldier )
{
	soldier.SetEnemyChangeCallback( "EnemyChanged_Standard" )
}


//////////////////////////////////////////////////////////
function UpdateAILethality( soldier, enemy )
{
	local accuracyMultiplier = AI_SOLDIER_ACCURACY_DEFAULT
	local weaponProficiency = AI_SOLDIER_PROFICIENCY_DEFAULT
	local accuracyMultiplierSpectre = AI_SPECTRE_ACCURACY_DEFAULT
	local weaponProficiencySpectre = AI_SPECTRE_PROFICIENCY_DEFAULT
	local accuracyMultiplierCaptain = AI_CAPTAIN_ACCURACY_DEFAULT
	local weaponProficiencyCaptain = AI_CAPTAIN_PROFICIENCY_DEFAULT
	local accuracyMultiplierPilot = AI_PILOT_ACCURACY_DEFAULT
	local weaponProficiencyPilot = AI_PILOT_PROFICIENCY_DEFAULT

	if ( "isHologram" in soldier.s )
		return

	local accuracyMultiplierSniper = 100
	local weaponProficiencySniper = 2

	if ( enemy && ( enemy.IsPlayer() && !enemy.IsTitan() ) || ( IsReskinnedPilot ( soldier ) || IsGhostPilot( soldier ) ) )
	{
		if ( Riff_AILethality() != eAILethality.Default )
		{
			switch ( Riff_AILethality() )
			{
				case eAILethality.TD_Low:
					accuracyMultiplier = 0.75
					accuracyMultiplierSpectre = 0.75
					accuracyMultiplierCaptain = 0.75
					accuracyMultiplierPilot = 0.75
					accuracyMultiplierSniper = 500

					weaponProficiency = 2
					weaponProficiencySpectre = 2
					weaponProficiencyCaptain = 2
					weaponProficiencyPilot = 2
					weaponProficiencySniper = 4
					break

				case eAILethality.TD_Medium:
					accuracyMultiplier = 1.0
					accuracyMultiplierSpectre = 1.0
					accuracyMultiplierCaptain = 1.0
					accuracyMultiplierPilot = 1.0
					accuracyMultiplierSniper = 1000

					weaponProficiency = 2
					weaponProficiencySpectre = 2
					weaponProficiencyCaptain = 2
					weaponProficiencyPilot = 2
					weaponProficiencySniper = 1000
					break

				case eAILethality.TD_High:
				case eAILethality.High:
					accuracyMultiplier = 1.0
					accuracyMultiplierSpectre = 1.0
					accuracyMultiplierCaptain = 3.0
					accuracyMultiplierPilot = 3.0
					accuracyMultiplierSniper = 1000

					weaponProficiency = 3
					weaponProficiencySpectre = 3
					weaponProficiencyCaptain = 3
					weaponProficiencyPilot = 3
					weaponProficiencySniper = 1000
					break

				case eAILethality.VeryHigh:
					accuracyMultiplier = 3.5
					accuracyMultiplierSpectre = 4.0
					accuracyMultiplierCaptain = 3.75
					accuracyMultiplierPilot = 4.0
					accuracyMultiplierSniper = 1000

					weaponProficiency = 4
					weaponProficiencySpectre = 4
					weaponProficiencyCaptain = 4
					weaponProficiencyPilot = 4
					weaponProficiencySniper = 1000
					break
			}
		}
	}

	local targetAccuracy
	local targetProficiency

	if ( soldier.IsSpectre() )
	{
		targetAccuracy = accuracyMultiplierSpectre
		targetProficiency = weaponProficiencySpectre
	}
	else if ( IsGruntCaptain( soldier ) )
	{
		targetAccuracy = accuracyMultiplierCaptain
		targetProficiency = weaponProficiencyCaptain
	}
	else if ( IsReskinnedPilot( soldier ) || IsGhostPilot( soldier ) )
	{
		targetAccuracy = accuracyMultiplierPilot
		targetProficiency = weaponProficiencyPilot
	}
	else
	{
		targetAccuracy = accuracyMultiplier
		targetProficiency = weaponProficiency
	}

	// Override with sniper settings if using snipers or smart pistol
	local activeWeapon = soldier.GetActiveWeapon()
	if ( activeWeapon != null )
	{
		local activeWeaponClassname = activeWeapon.GetClassname()
		switch ( activeWeaponClassname )
		{
			case "mp_weapon_dmr":
			case "mp_weapon_defender":
			case "mp_weapon_sniper":
			case "mp_weapon_sr_valkyrie":
			case "mp_weapon_smart_pistol":
				targetAccuracy = accuracyMultiplierSniper
				targetProficiency = weaponProficiencySniper
				break
		}

		if ( IsGhostPilot( soldier ) )
		{
			targetAccuracy = accuracyMultiplierSniper
			targetProficiency = weaponProficiencySniper
		}
	}
	soldier.kv.AccuracyMultiplier = targetAccuracy
	soldier.kv.WeaponProficiency = targetProficiency
}
Globalize( UpdateAILethality )

//////////////////////////////////////////////////////////
function EnemyChanged_Standard( soldier )
{
	UpdateAILethality( soldier, soldier.GetEnemy() )
}

function EnemyChanged_Rocket( soldier )
{
	if ( "isHologram" in soldier.s )
    	return

	if ( EnemyChangedSwitchWeapon( soldier ) && !( IsReskinnedPilot( soldier ) || IsGhostPilot( soldier ) ) )
		UpdateAILethality( soldier, null ) // standard accuracy when using rockets
	else
		UpdateAILethality( soldier, soldier.GetEnemy() )
}

//////////////////////////////////////////////////////////
function EnemyChangedSwitchWeapon( soldier )
{
	if ( "isHologram" in soldier.s )
    	return

	local atWeapon
	if ( "atWeapon" in soldier.s )
	{
		atWeapon = soldier.s.atWeapon
	}
	else
	{
		if ( IsReskinnedPilot( soldier ) || IsGhostPilot( soldier ) )
			atWeapon = GetRandomKeyFromWeightedTable( PILOT_AT_WEAPON_RATES, 1.0 )
		else
			atWeapon = GetRandomKeyFromWeightedTable( COOP_AT_WEAPON_RATES, 1.0 )
		soldier.s.atWeapon <- atWeapon
	}
	
	local startWeapon = soldier.kv.additionalequipment

	local useATWeapon = false
	local enemy = soldier.GetEnemy()

	local currentWeapon = soldier.GetActiveWeapon()
	if ( currentWeapon )
		currentWeapon = currentWeapon.GetClassname()

	if ( IsAlive( enemy ) && IsValidRocketTarget( enemy ) )
	{
		switch ( soldier.s.useRPGPreference )
		{
			case RPG_USE_ALWAYS:
				useATWeapon = true
				break

			case RPG_USE_RARE:
				// uses rockets if his team is down more 4 or more titans
				local team = soldier.GetTeam()
				if ( CompareTitanTeamCount( team ) <= -4 )
					useATWeapon = true
				break

			case RPG_USE_SOMETIMES:
				// uses rockets if his team is down more 2 or more titans
				local team = soldier.GetTeam()
				if ( CompareTitanTeamCount( team ) <= -2 )
					useATWeapon = true
				break
		}
	}

	if ( ( useATWeapon ) && ( currentWeapon != atWeapon ) )
	{
		if ( atWeapon == "mp_weapon_rocket_launcher" )
			soldier.kv.delayFirstShot = true
		else
			soldier.kv.delayFirstShot = false
		soldier.TakeActiveWeapon()
		soldier.GiveWeapon( atWeapon )
		if ( atWeapon == "mp_weapon_rocket_launcher" )
			GiveLaserSight( soldier )

		//printl( "thread give laser sight to ai " + soldier.entindex() )
		//thread TurnOnLaserSightForRocketLauncher( soldier )
	}
	else if ( !( useATWeapon ) && ( currentWeapon != startWeapon ) )
	{
		soldier.kv.delayFirstShot = false
		soldier.TakeActiveWeapon()
		soldier.GiveWeapon( startWeapon )
	}

	return useATWeapon
}

//////////////////////////////////////////////////////////
function TrySpottedCallout( guy, enemy )
{
	if ( !IsAlive( guy ) )
		return

	if ( !IsAlive( enemy ) )
		return

	if ( enemy.IsTitan() )
	{
		if ( guy.IsSpectre() ) //Spectre callouts
		{
			if ( Distance( guy.GetOrigin(), enemy.GetOrigin() ) < 1000 )
				PlaySpectreChatterToAll( "spectre_gs_spotclosetitancall_01", guy )
			else
				PlaySpectreChatterToAll( "spectre_gs_spotfartitan_1_1", guy )
		}
		else if ( !IsGhostPilot( guy ) ) // Grunt callouts
		{
			if ( Distance( guy.GetOrigin(), enemy.GetOrigin() ) < 1000 )
				PlaySquadConversationToAll( "aichat_spot_titan_close", guy )
			else
				PlaySquadConversationToAll( "aichat_callout_titan", guy )
		}

		SetSpottedToTeam( enemy, guy.GetTeam(), 2.0, guy )
	}
	else if ( enemy.IsPlayer() )
	{
		if ( guy.IsSpectre() ) //Spectre callouts
		{
			if ( Distance( guy.GetOrigin(), enemy.GetOrigin() ) < 1000 )
				PlaySpectreChatterToAll( "spectre_gs_engagepilotenemy_01_1", guy )
			else
				PlaySpectreChatterToAll( "spectre_gs_spotenemypilot_01_1", guy )

		}
		else if ( !IsGhostPilot( guy ) ) // Grunt callouts, excludes ghost pilots only!
		{
			if ( Distance( guy.GetOrigin(), enemy.GetOrigin() ) < 1000 )
			{
				PlaySquadConversationToAll( "aichat_engage_pilot", guy )
			}
			else
			{
				if ( CoinFlip() )
					PlaySquadConversationToAll( "aichat_callout_pilot_call_response", guy )
				else
					PlaySquadConversationToAll( "aichat_callout_pilot", guy )
			}
		}
		SetSpottedToTeam( enemy, guy.GetTeam(), 2.0, guy )
	}
}

function SetSpottedToTeam( entity, team, duration, spotter = null )
{
	if ( IsFFABased() && IsValid( spotter ) )
	{
		local owner = GetEntityOwningPlayer( spotter )
		if ( IsValid( owner ) )
		{
			entity.SpottedToPlayer( owner, duration )
			return
		}
	}

	local players = GetPlayerArray()

	//Minimap_CreatePingForTeam( team, entity.GetOrigin(), "vgui/HUD/firingPing", 0.25 )
	//Minimap_CreatePingForTeam( team, entity.GetOrigin(), "vgui/HUD/firingPing", 1.5 )
	//Minimap_CreatePingForTeam( team, entity.GetOrigin(), "vgui/HUD/firingPing", 2.75 )

	foreach ( player in players )
	{
		if ( player.GetTeam() != team )
			continue

		entity.SpottedToPlayer( player, duration )
	}
}
Globalize( SetSpottedToTeam )

//////////////////////////////////////////////////////////
// HasLaserSight should handle rare case of this thread running multiple times on npc
function TurnOnLaserSightForRocketLauncher( soldier )
{
	soldier.EndSignal( "OnDeath" )
	soldier.WaitSignal( "OnGiveWeapon" )

	local weapon = soldier.GetActiveWeapon()
	if ( weapon && weapon.GetClassname() == "mp_weapon_rocket_launcher" )
	{
		GiveLaserSight( soldier )  // auto cleans up on death or when weapon is taken
		//printl( "give laser sight to ai " + soldier.entindex() )
	}
}


function Spawn_GruntSquad( team, count, spawnOrigin, spawnAngles, squadName = null, force = false, spawnFunc = null )
{
	if ( spawnFunc == null )
		spawnFunc = SpawnGrunt

	return CreateNPCSForDroppod( team, count, spawnOrigin, spawnAngles, squadName, force, spawnFunc )
}

function Spawn_SpectreSquad( team, count, spawnOrigin, spawnAngles, squadName = null, force = false, spawnFunc = null )
{
	if ( spawnFunc == null )
		spawnFunc = SpawnSpectre

	return CreateNPCSForDroppod( team, count, spawnOrigin, spawnAngles, squadName, force, spawnFunc )
}

//this function allows you to pass a single spawnFunc or an array. That way you can spawn different kinds of AI in the same vehicle
function NPCSpawnFuncWrapper( count, index, spawnFunc, team, squadName, origin, angles )
{
	if ( type( spawnFunc ) == "array" )
		return __SpawnFuncArrayWrapper( count, index, spawnFunc, team, squadName, origin, angles )
	else
		return __SpawnFuncWrapper( count, index, spawnFunc, team, squadName, origin, angles )
}
Globalize( NPCSpawnFuncWrapper )


// Old NPC Pilots only spawn if there are 4 or less players/bots
function ShouldUseNPCPilots()
{
	return GetPlayerArray().len() <= 4
}
Globalize( ShouldUseNPCPilots )

// Added 'isArray = false' to the parameter list
function __SpawnFuncWrapper( count, index, spawnFunc, team, squadName, origin, angles, isArray = false )
{
	Assert( type( spawnFunc ) == "function" )
	local guy

	// 15% Chance for an NPC Pilot inside Grunt Pods, but only when bots aren't present
	if ( spawnFunc.getinfos().name == "SpawnGrunt" && ShouldUseNPCPilots() && RandomFloat( 0.0, 1.0 ) <= 0.15 )
	{
		guy = SpawnPilotInfantry( team, squadName, origin, angles )
	}
	// Existing Captain Logic
	else if ( ShouldSpawnCaptain( count, index, spawnFunc, isArray ) && spawnFunc.getinfos().name == "SpawnGrunt" )
	{
		guy = SpawnGruntCaptain( team, squadName, origin, angles )
	}
	else
	{
		guy = spawnFunc( team, squadName, origin, angles )
	}

	return guy
}

function __SpawnFuncArrayWrapper( count, index, spawnFuncArray, team, squadName, origin, angles )
{
	Assert( type( spawnFuncArray ) == "array" )
	Assert( index in spawnFuncArray )
	local spawnFunc = spawnFuncArray[ index ]

	return __SpawnFuncWrapper( count, index, spawnFunc, team, squadName, origin, angles, true )
}


function ShouldSpawnCaptain( count, index, spawnFunc, isArray = false )
{
	if ( spawnFunc == SpawnSpectre )
        return false

    if ( isArray )
        return false

	if ( count < 4 )
		return false

	if ( index != 3 )
		return false

	if ( RandomFloat( 0,1 ) >= CAPTAIN_NAME_FREQUENCY )
		return false

	return true
}
Globalize( ShouldSpawnCaptain )


//a unified function for spawning npc's in the droppod ( like the dropship has )
function CreateNPCSForDroppod( team, count, spawnOrigin, spawnAngles, squadName, force, spawnFunc )
{
	if ( !IsNPCSpawningEnabled( team ) && !force )
		return []

	local soldierEntities = []

	if ( !squadName )
		squadName = GetFreeSquadName( team )

	for ( local idx = 0; idx < count; idx++ )
	{
		local ent = NPCSpawnFuncWrapper( count, idx, spawnFunc, team, squadName, spawnOrigin, spawnAngles )
		if ( !ent )
			continue

		soldierEntities.append( ent )

		ent.Anim_ScriptedPlay( "pt_dp_idle_a" )
		ent.MakeInvisible()
		local weapon = ent.GetActiveWeapon()
		if ( IsValid( weapon ) )
			weapon.MakeInvisible()
		wait 0
	}

	// because of wait 0 above, entities could die before returning
	local finalSoldiers = []
	foreach ( soldier in soldierEntities )
	{
		if ( IsAlive( soldier ) )
			finalSoldiers.append( soldier )
	}

	return finalSoldiers
}
Globalize( CreateNPCSForDroppod )
//////////////////////////////////////////////////////////
function SpawnGrunts( dropPod, team, squadName, spawnFunc )
{
	local spawnOrigin = dropPod.GetOrigin()
	local spawnAngles = dropPod.GetAngles()

	local soldierEntities = []

	local orgs = []
	local forwards = []
	FillEntitySpawnPositions( spawnOrigin, spawnAngles, "npc_soldier", orgs, forwards )

	local numNPCs = 4
	if ( spawnFunc == SpawnSpectre )
		numNPCs = 3

	for ( local idx = 0; idx < numNPCs && idx < orgs.len(); idx++ )
	{
		local ent = NPCSpawnFuncWrapper( numNPCs, idx, spawnFunc, team, squadName, spawnOrigin, spawnAngles )

		if ( !ent )
			continue

		soldierEntities.append( ent )

		AddTrackRef( ent )

		ent.SetOrigin( orgs[idx] )
		ent.SetVelocity( Vector( 0, 0, 0 ) )
		ent.SetForwardVector( forwards[idx] )
	}

	ActivateFireteamDropPod( dropPod, null, soldierEntities )
	return soldierEntities
}


__uniqueId_team_imc <- 0
__uniqueId_team_militia <- 0

//////////////////////////////////////////////////////////
function GetUniqueTeamId( team )
{
	if ( team == TEAM_IMC )
	{
		return ++__uniqueId_team_imc
	}
	else
	{
		return ++__uniqueId_team_militia
	}
}


//////////////////////////////////////////////////////////
function GetPlayerSpectreSquadName( player )
{
	return "player" + player.entindex() + "spectreSquad"
}


//////////////////////////////////////////////////////////
function SpawnSpectre( team, squadName, origin, angles, alert = true, weapon = null, hidden = false )
{
	team = GetProperTeamValue( team )
    local model
    local alertVal = alert ? 1 : 0

	if ( weapon == null )
        weapon = Random( ::SPECTRE_WEAPON_POOL )

    if ( team == TEAM_IMC )
        model = IMC_SPECTRE_MODEL
    else if ( team == TEAM_MILITIA )
        model = MILITIA_SPECTRE_MODEL
    else
        model = NEUTRAL_SPECTRE_MODEL

	local spectre = CreateEntity( "npc_spectre" )
	spectre.kv.spawnflags = 131072 | 512 | 4 // don't drop grenade, fall to ground, fade corpse
	spectre.kv.AccuracyMultiplier = AI_SPECTRE_ACCURACY_DEFAULT
	spectre.kv.alwaysalert = alertVal
	spectre.kv.reactChance = 0
	spectre.kv.reactFriendlyChance = 0
	spectre.kv.physdamagescale = 1.0
	spectre.kv.WeaponProficiency = AI_SPECTRE_PROFICIENCY_DEFAULT
	spectre.kv.NumGrenades = 0
	spectre.kv.teamnumber = team
	spectre.kv.additionalequipment = weapon

	spectre.SetModel( model )
	spectre.SetOrigin( origin )
	spectre.SetAngles( angles )
	spectre.kv.squadname = squadName

	if ( hidden )
		spectre.Hide()	//may want to hide before spawning to avoid pop in scripted model swaps

	DispatchSpawn( spectre, true )
	ApplyIronsights( spectre, weapon )

    spectre.ConnectOutput( "OnGainEnemyLOS", OnSpectreSeeEnemy )

    return spectre
}

//////////////////////////////////////////////////////////
function SpectreEyeGlow( spectre )
{
	return
	//printl( "eye glow" )
	local env_sprite = CreateEntity( "env_sprite" )
	env_sprite.SetOrigin( spectre.GetOrigin() )
//	titan.GetAttachmentOrigin( titan.LookupAttachment( "CAMERA_EYE" ) )
//	titan.s.laserScanAttachPoint <- "CAMERA_EYE"
	env_sprite.SetParent( spectre, "EYEGLOW" )
	env_sprite.kv.rendermode = 9 //World glow, uses proxy size for visibility
	env_sprite.kv.rendercolor = "233 67 67 255"  //red
	env_sprite.kv.rendercolorFriendly = "67 87 233 255"	// blue
	env_sprite.SetTeam( spectre.GetTeam() )			// must set TEAM
	env_sprite.kv.model = "sprites/glow_05.vmt"
	env_sprite.kv.scale = "0.04"
	env_sprite.kv.GlowProxySize = 1.0
	env_sprite.kv.HDRColorScale = 15.0
	DispatchSpawn( env_sprite, false )
	spectre.s.eye_glow <- env_sprite

	spectre.EndSignal( "OnDestroy" )
	spectre.WaitSignal( "OnDeath" )
	spectre.s.eye_glow.Kill()
}


//////////////////////////////////////////////////////////
function SpectreFollow( spectre, player )
{
	spectre.SetShortTitle( "" )
	spectre.SetBossPlayer( player )
	//spectre.SetTitle( "Spectre" )

	spectre.InitFollowBehavior( player, AIF_FIRETEAM )
	spectre.EnableBehavior( "Follow" )
}


//////////////////////////////////////////////////////////
function disable_npcs()
{
	FlagSet( "disable_npcs" )
	printl( "disabling_npcs" )
	local guys = GetNPCArray()
	foreach ( guy in guys )
	{
		if ( guy.GetClassname() == "npc_turret_mega" )
			continue
		if ( guy.GetClassname() == "npc_turret_mega_bb" )
			continue
		if ( guy.GetClassname() == "npc_turret_sentry" )
			continue
		if ( guy.GetClassname() == "npc_titan" )
			continue
		if (guy.GetClassname() == "npc_dropship" && "dogfighter" in guy.s )
			continue

		guy.Kill()
	}
}


function ResetNPCs()
{
	local guys = GetNPCArray()
	foreach ( guy in guys )
	{
		if ( guy.GetClassname() == "npc_turret_mega" )
			continue
		if ( guy.GetClassname() == "npc_turret_mega_bb" )
			continue
		if ( guy.GetClassname() == "npc_turret_sentry" )
			continue

		if ( guy.GetClassname() == "npc_titan" && IsValid( guy.GetTitanSoul() ) )
		{
			guy.GetTitanSoul().Destroy()
		}

		guy.Destroy()
	}
}

//////////////////////////////////////////////////////////
function Disable_IMC()
{
	FlagSet( "Disable_IMC" )
	printl( "Disable_IMC" )
	local guys = GetNPCArray()
	foreach ( guy in guys )
		if ( guy.GetTeam() == TEAM_IMC )
			guy.Kill()
}


//////////////////////////////////////////////////////////
function Disable_MILITIA()
{
	FlagSet( "Disable_MILITIA" )
	printl( "Disable_MILITIA" )
	local guys = GetNPCArray()
	foreach ( guy in guys )
		if ( guy.GetTeam() == TEAM_MILITIA )
			guy.Kill()
}

function Disable_SPECTRE()
{

}

//////////////////////////////////////////////////////////
function IsNPCSpawningEnabled( team = null )
{
	if( GAMETYPE ==  DEVTEST)
		return false

	if ( Riff_AllowNPCs() != eAllowNPCs.Default )
	{
		if ( Riff_AllowNPCs() == eAllowNPCs.None )
			return false

		return true
	}

	if ( Flag( "disable_npcs" ) )
		return false
	if ( team == TEAM_MILITIA && Flag( "Disable_MILITIA" ) )
		return false
	if ( team == TEAM_IMC && Flag( "Disable_IMC" ) )
		return false

	return true
}

//////////////////////////////////////////////////////////
function ShouldSpawnSpectre( team )
{
	if ( Riff_AllowNPCs() != eAllowNPCs.Default )
	{
		return (Riff_AllowNPCs() == eAllowNPCs.SpectreOnly)
	}

	if ( ( team == TEAM_IMC ) && ( Flag( "AllSpectreIMC" ) ) )
		return true

	if ( ( team == TEAM_MILITIA ) && ( Flag( "AllSpectreMilitia" ) ) )
		return true

	if ( ( team == TEAM_IMC ) && ( Flag( "NoSpectreIMC" ) ) )
		return false

	if ( ( team == TEAM_MILITIA ) && ( Flag( "NoSpectreMilitia" ) ) )
		return false

	if ( GetCurrentPlaylistVarInt( "no_spectres", 0 ) )
		return false

	if ( ( Flag( "AllSpectre" ) ) )
		return true

	switch ( level.spectreSpawnStyle )
	{
		case eSpectreSpawnStyle.MORE_FOR_ENEMY_TITANS:
			local enemyTeam = GetOtherTeam(team)
			local titanCount = GetTitanCount( enemyTeam )
			local spectreCount = GetSpectreCount( team )

		//	local desiredSpectreCount = GraphCapped( titanCount, 1, 4, -3.0, 9.0 )
			local desiredSpectreCount = GraphCapped( titanCount, 1, 5, -2.0, 10.0 )

			return spectreCount < desiredSpectreCount

		case eSpectreSpawnStyle.MAP_PROGRESSION:

			local spectreCount = GetSpectreCount( team )

			local progress = GetMatchProgress()
			if ( progress < 25 )
				return spectreCount <= 0

			local maxAI = GetMaxAICount( team )
			if ( progress < 50 )
				return spectreCount <= 5

			local maxSpectres = max( maxAI * 0.3, 5 )
			return spectreCount <= maxSpectres
	}

	Assert( 0, "What?" )
}

//////////////////////////////////////////////////////////
function UpdateEnemyMemoryDumpAndIncreaseMaxEnemyDist( guy )
{
	UpdateEnemyMemoryFromTeammates( guy )
	guy.kv.maxEnemyDist = 16000
}

function GuyPathfindingFailsafe( guy )
{
	local hull
	if ( guy.IsTitan() )
	{
		hull = HULL_TITAN
	}
	else
	{
		hull = HULL_HUMAN
	}

	local nearestNode = GetNearestNodeToPos( guy.GetOrigin() )
	local neighborNodes = GetNeighborNodes( nearestNode, 3, hull )
	local index = Random( neighborNodes )

	if ( index == null || index < 0 )
	{
		guy.Kill()
		return
	}

	local origin = GetNodePos( index, hull )
	guy.AssaultPoint( origin )
	guy.EndSignal( "OnDeath" )

	thread GuyTeleportsOnPathFail( guy, origin )

	wait 0.5
	guy.DisableBehavior( "Assault" )
}

function GuyTeleportsOnPathFail( guy, origin )
{
	guy.EndSignal( "OnFailedToPath" )

	local e = {}
	e.waited <- false
	OnThreadEnd(
		function() : ( guy, origin, e )
		{
			if ( !IsAlive( guy ) )
				return

			// wait was cut off
			if ( !e.waited )
				guy.SetOrigin( origin )
		}
	)

	wait 2
	e.waited = true
}

function CreateStrictAssaultEnt( origin, angles = null, radius = STANDARDGOALRADIUS )
{
	local assaultnode = CreateEntity( "assault_assaultpoint" )
	assaultnode.kv.assaulttimeout 	= 3.0
	assaultnode.kv.assaulttolerance = 0
	assaultnode.kv.arrivaltolerance = radius
	assaultnode.kv.allowdiversion	= 0
	assaultnode.kv.strict			= 1
	assaultnode.kv.nevertimeout		= 1

	if ( angles )
	{
		assaultnode.kv.faceAssaultPointAngles = 1
		assaultnode.SetAngles( angles )
	}

	assaultnode.SetOrigin( origin )
	DispatchSpawn( assaultnode )

	return assaultnode
}

function CreateAssaultEnt( origin, angles = null, radius = STANDARDGOALRADIUS )
{
	local assaultnode = CreateEntity( "assault_assaultpoint" )
	assaultnode.kv.assaulttimeout 	= 3.0
	assaultnode.kv.assaulttolerance = radius
	assaultnode.kv.arrivaltolerance = radius
	assaultnode.kv.allowdiversion	= 1
	assaultnode.kv.strict			= 0
	assaultnode.kv.nevertimeout		= 1

	if ( angles )
	{
		assaultnode.kv.faceAssaultPointAngles = 1
		assaultnode.SetAngles( angles )
	}

	assaultnode.SetOrigin( origin )
	DispatchSpawn( assaultnode )

	return assaultnode
}

function SquadGotoOrigin( group, origin, radius = STANDARDGOALRADIUS )
{
	foreach( member in group )
		thread GotoOrigin( member, origin, radius )
}

function SquadAssaultOrigin( group, origin, radius = STANDARDGOALRADIUS )
{
	foreach( member in group )
		thread AssaultOrigin( member, origin, radius )
}

function GotoOrigin( guy, origin, radius = STANDARDGOALRADIUS )
{
	waitthread SendAIToAssaultPoint( guy, origin, null, radius, CreateStrictAssaultEnt )
}

function AssaultOrigin( guy, origin, radius = STANDARDGOALRADIUS )
{
	waitthread SendAIToAssaultPoint( guy, origin, null, radius, CreateAssaultEnt )
}

function SendAIToAssaultPoint( guy, origin, angles, radius = STANDARDGOALRADIUS, creatAssaultPointFunc = CreateStrictAssaultEnt )
{
	Assert( IsAlive( guy ) )
	guy.Anim_Stop() // in case we were doing an anim already
	guy.EndSignal( "OnDeath" )

	local allowFlee = guy.GetAllowFlee()
	local allowHandSignal = guy.GetAllowHandSignals()

	guy.AllowFlee( false )
	guy.AllowHandSignals( false )

	local assaultEnt = creatAssaultPointFunc( origin, angles, radius )

	OnThreadEnd(
		function() : ( assaultEnt )
		{
			assaultEnt.Kill()
		}
	)

	guy.AssaultPointEnt( assaultEnt )
	//thread DebugAssaultEnt( guy, assaultEnt )
	guy.WaitSignal( "OnFinishedAssault" )

	guy.AllowFlee( allowFlee )
	guy.AllowHandSignals( allowHandSignal )
}
Globalize( SendAIToAssaultPoint )

function GetRandomCaptainName( team )
{
	local imcCaptainNames = [
		"Heppe", "Roycewicz", "Dickinger", "Hackathorn", "Arnett", "Diamand", "Allen", "Snyder", "Sullivan", "Hatchett",
		"McLeod", "Ferriz", "Ichige", "Barb", "Boyle", "Lor", "Chong", "Dionne", "Yuen", "Sun-Kwon", "Pulaski", "Cunningham", 
		"Hughes", "Lambert", "Sosnowski", "Bartlett", "Burbridge", "McCoy", "Cangiano", "McCarthy", "Barcalay", "Sturges", 
		"Hammon", "Deerson", "Mecklenburg", "Felton", "Lerma", "Smith", "Fiedler", "Ritchie", "Winslow", "Sizemore", "Mensa",
		"Keefe", "Keating", "Virginia", "Carver", "Schanz", "Thurman", "McCann", "Adoti", "Calhoun", "Takenouchi", "Warren",
		"Song", "Conger", "Emslie", "Gompert", "Persson", "Haggerty", "Faust", "Shiring", "Duvall", "Rahm", "Harding", "Sagan",
		"Lipstock", "Wallcroft", "Byrne", "Nelson", "Lang", "Dietrich", "Mendoza", "Slater", "Bowden", "Voight", "Heath", 
		"Flynn", "Fleming", "Fletcher", "Roman", "Keyes", "Almagro", "Rorke", "Roche", "Tariq", "Tyndall", "Bates", "Radcliffe",
		"Reece", "Mace", "Arthur", "Simone", "Vance", "Erikson", "Magnusson", "Sykes", "Dane", "Price", "Sanderson", "Adler",
		"Wolf", "Bannon", "Marshall", "Lukin", "Lukas", "Luke", "Gordon", "Desmond", "York", "Lancaster", "Midas", "Holt", 
		"Wayland", "Pepper", "Copeland", "Foster", "Haile", "Ram", "Choi", "Imagawa", "Walther", "Weber", "Loiselle", "Fujiwara", 
		"Halden", "Laswell", "Chernov", "Sato",
	]
	
	local militiaCaptainNames = [
		"Hendry", "Cotterell", "Ramirez", "Walden", "Stone", "McCandlish", "Capparelli", "Perez", "Bennett", "Palmer",
		"Grigsby", "Biancalana", "Altamirano", "Kalas", "Miller", "Tullis", "Barfield", "Fresnel", "Rutledge", "Bryant", 
		"Glenn", "LeBlanc", "Baker", "Shoberg", "Gaines", "Powers", "Abrahamsson", "Roebuck", "Bell", "Nakamura", "Payne",
		"Papouban", "Ehrenberg", "Hakik", "Meas", "Redetzke", "Slayback", "DeRose", "Fukuda", "Rico", "Sommers", "Reynolds", 
		"Wong", "Oliveira", "Sue", "Minx", "Bui", "Parsons", "Collins", "Reyes", "Delacourt", "Stroud", "Harris", "Garcia",
		"Cho", "Kim", "Aki", "Medina", "Fujita", "Grimenstein", "Mitchell", "Cole", "Beck", "Carlyle", "Webber", "Webb",
		"Burrell", "Braxton", "Landinger", "Ibrahim", "Cruz", "Daniels", "Nguyen", "Aramaki", "Pryce", "Roberts", "Rasmus",
		"Foley", "Gomez", "Pondsmith", "Harper", "Mason", "Salazar", "Crosby", "Dowd", "Barry", "Wilson", "Zayd", "Garnett",
		"Kaplan", "Weston", "Griggs", "Lopez", "West", "Vasquez", "Lozano", "Cook", "Pyle", "Ryan", "Drew", "Lee", "Freeman",
		"Ortega", "Norris", "Lyons", "Reginald", "Shane", "Wyatt", "Gonzavi", "Hoyt", "Davis", "Cross", "Holden", "Rivera",
		"Allen", "Gallagher", "Burns", "Westbrook", "Booth", "Grove", "Morgan", "Redd", "Manning", "Vincent", "Jules", "Torres",
		"Mann", "Neil", "Otis", "Teller", "Jackie", "Bruce", "Banks", "Oswald", "Bowman", "Leo", "London", "Franklin", "Diaz",
	]

	if ( team == TEAM_IMC )
		return Random( imcCaptainNames )
	else
		return Random( militiaCaptainNames )
}
Globalize( GetRandomCaptainName )


function SetGlobalNPCHealth( healthValue ) //Debug, for trailer team
{
	local npcArray = GetNPCArray()

	foreach( npc in npcArray )
	{
		npc.SetMaxHealth( healthValue )
		npc.SetHealth( healthValue )
	}
}

function RandomizeMinionWeapon( npc )
{
    if ( IsSuicideSpectre( npc ) )
        return

    local weapon
    if ( npc.IsSpectre() )
        weapon = Random( ::SPECTRE_WEAPON_POOL )
    else
        weapon = GetGruntWeapon( npc.GetTeam() )

    GiveMinionWeapon( npc, weapon )
}
Globalize( RandomizeMinionWeapon )

function GiveMinionWeapon( npc, weapon )
{
	npc.kv.additionalequipment = weapon
	npc.TakeActiveWeapon()

	local sightMod = "iron_sights"
	switch ( weapon )
	{
		case "mp_weapon_shotgun":
		case "mp_weapon_twinb_shotgun":
		case "mp_weapon_autopistol":
		case "mp_weapon_semipistol":
		case "mp_weapon_smart_pistol":
		case "mp_weapon_wingman":
		case "mp_weapon_wingman_elite":
			sightMod = ""
			break

		case "mp_weapon_dmr":
		case "mp_weapon_sniper":
		case "mp_weapon_sr_valkyrie":
			sightMod = "scope_6x"
			break
	}

	if ( sightMod != "" )
		npc.GiveWeapon( weapon, [ sightMod ] )
	else
		npc.GiveWeapon( weapon )
}
Globalize( GiveMinionWeapon )

function ApplyIronsights( npc, weapon )
{
	local sightMod = "iron_sights"
	switch ( weapon )
	{
		case "mp_weapon_shotgun":
		case "mp_weapon_twinb_shotgun":
		case "mp_weapon_autopistol":
		case "mp_weapon_semipistol":
		case "mp_weapon_smart_pistol":
		case "mp_weapon_wingman":
		case "mp_weapon_wingman_elite":
			return

		case "mp_weapon_dmr":
		case "mp_weapon_sniper":
		case "mp_weapon_sr_valkyrie":
			sightMod = "scope_6x"
			break
	}

	npc.kv.additionalequipment = weapon
	npc.TakeActiveWeapon()
	npc.GiveWeapon( weapon, [ sightMod ] )	
}
Globalize( ApplyIronsights )


//npc grenade settings
const NPC_GRENADE_TARGET_LOCK = 8.0
const NPC_GRENADE_SQUAD_COOLDOWN = 12.0
const NPC_GRENADE_MIN_DIST = 300
const NPC_GRENADE_MAX_DIST = 1800

//determines if a target is valid for a grenade throw: living guys, spectres, players, turrets, megaturret, checks the entity classname directly 
function NPCGrenade_IsValidTarget( target, targetGrunts) 
{
	if (!IsAlive( target))
		return false
	if ( target.IsPlayer())
		return true
	local cls = target.GetClassname()
	if ( cls == "npc_turret_sentry"  || cls == "npc_turret_mega")
		return true
	if ( targetGrunts && (cls == "npc_soldier" || cls == "npc_spectre") )
		return true
	return false  //Claire: no else required, returns false anyway
}
function NPCGrenade_CanThrow( npc, target ) // checks if we can even throw to avoid excess work
{ 
	local now = Time()
	if ( "grenadeLockedUntil" in target.s && target.s.grenadeLockedUntil > now ) 
		return false
	
	local squad = npc.Get( "squadname" )
	if (squad != "" && "npcGrenadeSquadTime" in level && squad in level.npcGrenadeSquadTime )
	{
		if( level.npcGrenadeSquadTime[ squad] > now)
			return false
	}
return true

}
function NPCGrenade_Claim( npc, target ) //claims a target that we want to throw a grenade at, nobody else in our squad will throw
{
	local now = Time()
	target.s.grenadeLockedUntil <- now + NPC_GRENADE_TARGET_LOCK

	local squad = npc.Get( "squadname" )
	if ( squad == "" )
		return
	
	if ( !( "npcGrenadeSquadTime" in level ) )
		level.npcGrenadeSquadTime <- {} 
	level.npcGrenadeSquadTime[ squad ] <- now + NPC_GRENADE_SQUAD_COOLDOWN
}

// Somewhat hacky way to get AI to throw grenades. Good enough for now. <==== (Thank you respawn very cool!!!! -claire)
function SimulateGrenadeThrowing( npc, onlyRooftopCombat = true, targetGrunts = false )
{
	thread SimulateGrenadeThink( npc, onlyRooftopCombat, targetGrunts )
}
Globalize( SimulateGrenadeThrowing )

function SimulateGrenadeThink(npc, onlyRooftopCombat, targetGrunts)
{
	if ( "isHologram" in npc.s )
		return

	npc.EndSignal("OnDestroy")
	npc.EndSignal("OnDeath")
	npc.EndSignal("Stop_SimulateGrenadeThink")

	AddAnimEvent(npc, "grenade_throw", NPCGrenadeThrow)

	OnThreadEnd(
		function(): (npc) {
			if (IsAlive(npc) && "serverAnimEvents" in npc.s && "grenade_throw" in npc.s.serverAnimEvents)
				DeleteAnimEvent(npc, "grenade_throw", NPCGrenadeThrow)
		}
	)

	local grenades = Random( [ "mp_weapon_frag_grenade", "mp_weapon_frag_grenade", "mp_weapon_frag_grenade", 
							   "mp_weapon_grenade_emp", "mp_weapon_grenade_emp", 
							   "mp_weapon_smoke_grenade" ] )
							   
	if ( !npc.GetOffhandWeapon( 0 ) ) 
		npc.GiveOffhandWeapon( grenades, 0)

	local minDistSqr = NPC_GRENADE_MIN_DIST * NPC_GRENADE_MIN_DIST
	local maxDistSqr = NPC_GRENADE_MAX_DIST * NPC_GRENADE_MAX_DIST //squares your min/max values for proper ranging

	wait RandomFloat( 0.0, 15.0 ) 

	for (;;) {
		wait RandomFloat(4.5, 5.5)

		local target = npc.GetEnemy()

		if ( !NPCGrenade_IsValidTarget( target, targetGrunts) )
			continue

		local npcPos = npc.GetWorldSpaceCenter()
		local targetPosition = target.IsPlayer() ? target.EyePosition() : target.GetWorldSpaceCenter( ) 

		local distSqr = DistanceSqr( targetPosition, npcPos )
		if( distSqr > maxDistSqr || distSqr < minDistSqr) 
			continue 

		//Intent is to use this as a rooftop deterent, not normal combat.
		if (onlyRooftopCombat && targetPosition.z - npcPos.z < 75)
			continue

		if ( !npc.IsInterruptable() || !NPCGrenade_CanThrow( npc, target))
			continue

		if (!npc.CanSee( target ) )
			continue 
		
		//if (npc.CanSee( target ) ) 
			//continue
			//Claire commented out: this results in NPCs throwing at in-range-but-not-visible enemies. leaving to retool for blind-throwing behavior later
			//i hate the players and want them to die
	
		
		NPCGrenade_Claim( npc, target ) 
		npc.Anim_ScriptedAllowPain(true)
		npc.Anim_ScriptedPlay("coop_grenade_throw")
		npc.WaittillAnimDone()
		npc.Anim_ScriptedAllowPain(false)
		npc.AssaultPointEnt(npc.s.assaultPoint)
			
		wait RandomFloat( 20.0, 50.0) //wait a random amount of time, then keep looking
	}
}


function NPCGrenadeThrow( npc )
{
	Assert(IsValid(npc))

	local id = npc.LookupAttachment("R_HAND")
	local npcPos = npc.GetAttachmentOrigin(id)
	local weapon = npc.GetOffhandWeapon(0)

	local enemy = npc.GetEnemy()

	if ( !IsValid(weapon) || !IsValid( enemy ) )
		return

	local throwPosition
	if (enemy.IsPlayer())
		throwPosition = enemy.EyePosition()
	else
		throwPosition = enemy.GetWorldSpaceCenter()

	throwPosition += Vector(RandomFloat(-64, 64), RandomFloat(-64, 64), RandomFloat(-32, 32))

	local vel = GetVelocityForDestOverTime(npcPos, throwPosition, 2.0)
	local frag = weapon.FireWeaponGrenade(npcPos, vel, Vector(0, 0, 0), 3.0, damageTypes.GibBullet | DF_IMPACT | DF_EXPLOSION | DF_SPECTRE_GIB, DF_EXPLOSION | DF_RAGDOLL | DF_SPECTRE_GIB, PROJECTILE_NOT_PREDICTED, false, false)

	frag.SetOwner(npc)
	Grenade_Init(frag, weapon)
	thread TrapExplodeOnDamage(frag, 20, 0.0, 0.0)

	if ( npc.IsSpectre() )
		EmitSoundOnEntity( npc, SPECTRE_GRENADE_OUT )
	else  // Grunt callouts, INCLUDES GHOST PILOTS AND NPC PILOTS
		PlaySquadConversationToAll( "aichat_grenade_incoming", npc )
		// EmitSoundOnEntity( npc, GRUNT_GRENADE_OUT )
}

//HACK! -> DO NOT SHIP - this should be in code
function SimulateSpectreRodeo( spectre )
{
	thread SimulateSpectreRodeoThink( spectre )
}
Globalize( SimulateSpectreRodeo )

function SimulateSpectreRodeoThink(spectre)
{
	spectre.EndSignal("OnDestroy")
	spectre.EndSignal("OnDeath")
	spectre.EndSignal("OnLeeched")

	wait 1.0
	if (IsSuicideSpectre(spectre))
		return
	if (IsSniperSpectre(spectre))
		return
	if (IsBubbleShieldMinion(spectre))
		return

	while (1) {
		wait 1.0

		local enemy = spectre.GetEnemy()
		if (!IsAlive(enemy))
			continue

		if (!enemy.IsTitan())
			continue

		local titan = spectre.GetEnemy()
		Assert(titan.IsTitan())
		Assert(IsAlive(titan))

		if (!CanSpectreRodeo(spectre, titan))
            continue

        // --- RODEO WEAPON CHECK ---
        local currentWeapon = spectre.GetActiveWeapon()
        local primaryWeapon = spectre.kv.additionalequipment 

        // If they have a weapon out and it's not their primary, swap it
        if ( currentWeapon && currentWeapon.GetClassname() != primaryWeapon )
        {
            spectre.TakeActiveWeapon()
            spectre.GiveWeapon( primaryWeapon )
        }

        thread SpectreRodeo(spectre, titan)
		return
	}
}

function CoopTD_OnSoldierOrSpectreSpawn(npc)
{
	if (RandomInt(100) < 20)
		SimulateGrenadeThrowing( npc, false, true )
}

function CoopTD_EnableSpectreRodeo(spectre)
{
	local mode = GameRules.GetGameMode()
	
	if ( mode != TITAN_BRAWL )
	{
		SimulateSpectreRodeo(spectre)
	}
}
