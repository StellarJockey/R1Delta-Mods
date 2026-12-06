FO's NPC Pilots and Titans
-
* Bot players have been created for R1Delta through Wulfheart's Pilot Bots mod. However, if there are only 4 or fewer players/bots in the match, FO's legacy NPC Pilots and Titans will spawn instead. The NPC "Pilots" are essentially just re-skinned Grunts I tricked the game into treating like players, although the bots' advanced movement was never possible to program for them. They have a 15% chance to spawn along Grunts in drop pods (à la Battle of Demeter). They can also (kinda) use Pilot tacticals such as cloak, stim, hologram, and deployable cover.
* There is also a rare chance for a squad of spec-ops variants to spawn called Ghost Pilots. They function almost identically to Sniper Spectres. The only difference is that they're even less common and will have suppressed versions of any primary, not just snipers, and will not appear on the minimap.


Spectre Variants
-
Sniper Spectres:
* There is a rare chance for a group of Sniper Spectres to spawn starting after two minutes. They can have any of the three sniper weapons. They will always be cloaked and will only de-cloak when they have line of sight on an enemy to shoot.

Suicide Spectres:
* There is a random chance for a wave of them to spawn after 4.5 minutes. They have 1200 HP so that Grunts don't drop them immediately. They do increased damage to both Pilots and Titans, but will die without exploding if they take enough damage.
* A Pilot melee will instant-kill them without blowing up, as will any kind of electrical damage.
* Getting stepped on by a Titan, hit by any Titan weapon, or any laser damage WILL blow them up.


Difficulty
-
By default, this mod sets the AI lethality to Very High. Simply bump it down to High or Normal if you find the AI to be too overbearing. They'll still do the same damage as a player; they'll just be less accurate.


Other Quality of Life Changes
-
* Map, weapon, and item descriptions contain more information
* All weapons now have upscaled preview images
* Dropship will take off as soon as all living players are in
* All Titans have been given the increased health of their TF|2 counterparts
* IMC Spectres now use the Militia (Mk.I) model on The Refueling Raid, since the Mk.II model isn't canonically introduced until The Colony
* The team you pick in the lobby will always be the team you're assigned to in-game
* Campaign mission briefings will now play in full
* Titans will have a chance to use any Titan execution, regardless of the chassis, since they were (almost) all animated
* Grunts have a bit more health now and will capture points faster in Hardpoint
* Harvester in Frontier Defense has been given increased HP


HOW TO CHANGE NPC SETTINGS
-
(Instructions below)


Max Number of NPCs
-
* Go into `\scripts\vscripts\mp\_ai_game_modes`
* ctrl + f to find:
	
    `level.max_npc_per_side = usePilots ? 24 : 12`
	
    `level.max_npc_per_side_small = usePilots ? 20 : 9`

* To me, 24 feels about right for most maps, but you can raise or lower it to whatever you feel like.
* 20 is for smaller maps that feel overcrowded with lots of minions.
* 12 and 9 are the defaults for when there are too many bots/players


Adjust NPC AI
-
* Go into `\scripts\vscripts\mp\_ai_soldiers`
* ctrl + f to find:

    `function UpdateAILethality( soldier, enemy )`

* The enemy accuracy and proficiency will change depending on the difficulty.
* As far as I can tell, 4 seems to be the highest meaningful value.


NPC Titans per Team
-
* Go into `\scripts\vscripts\mp\_ai_npc_titans`
* ctrl + f to find:

 	`function ShouldSpawnPilotWithTitan( team ) // Titan Spawns per Team`

* The limits will be inside the function.
* Your team will have 5 NPC Titans and the enemy will have 6. This makes it a fair 6v6 fight

* You can also go into `\scripts\vscripts\mp\_ai_npc_titans`
* ctrl + f to find:
	
    `local spawnDelay = RandomFloat( 20.0, 90.0 )`

* Your team will have a longer wait time to respawn NPC Titans, depending on the difficulty


Special NPC Waves
-
* Sniper Spectres, Suicide Spectres, Cloak Drones, Ghost Pilots, Gunships have a chance to spawn in waves.

* Go into `\scripts\vscripts\mp\_ai_game_modes`
* ctrl + f to find:

    `function SuicideSpectreWaveThink( team )`
   
    `function GunshipWaveThink( team )`
   
    And so on...

* From here, you can adjust how often waves happen and how many NPCs they spawn


Console Commands
-
* Press ~ to open the console ( 1 means enabled, 0 means disabled )

    `delta_play_hitsounds 0` (disables the distracting sfx when shooting enemies)
    `delta_play_killsounds 0`  (same but for killing enemies)
    `sv_cheats 1; notarget; noclip;` (makes NPCs not target you and enables free roam)
