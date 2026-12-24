/**
 * love-app/tools/skins/index.mjs
 * Registry of redesigned Neo-Arcane / Gothic Ink creature skins inside love-app/.
 * Merged over legacy /src/ renderers by bake_horde_atlases.mjs and bake_bestiary_hd_atlas.mjs.
 */

import * as zombie from './enemies/zombie.mjs';
import * as exploder from './enemies/exploder.mjs';
import * as graveGorgon from './enemies/graveGorgon.mjs';
import * as bat from './enemies/bat.mjs';
import * as trailCrawler from './enemies/trailCrawler.mjs';
import * as stalker from './enemies/stalker.mjs';
import * as splitter from './enemies/splitter.mjs';
import * as splitterMini from './enemies/splitterMini.mjs';
import * as cryptWeaver from './enemies/cryptWeaver.mjs';
import * as plagueApothecary from './enemies/plagueApothecary.mjs';
import * as shielded from './enemies/shielded.mjs';
import * as chainFlayer from './enemies/chainFlayer.mjs';
import * as maidenThorns from './enemies/maidenThorns.mjs';
import * as dullahanVanguard from './enemies/dullahanVanguard.mjs';
import * as shooter from './enemies/shooter.mjs';
import * as forgePyreguard from './enemies/forgePyreguard.mjs';
import * as golem from './enemies/golem.mjs';
import * as basaltGargoyle from './enemies/basaltGargoyle.mjs';
import * as necro from './enemies/necro.mjs';
import * as tollBellringer from './enemies/tollBellringer.mjs';
import * as runeScribe from './enemies/runeScribe.mjs';
import * as sniperCultist from './enemies/sniperCultist.mjs';
import * as mirrorBanshee from './enemies/mirrorBanshee.mjs';
import * as voidScavenger from './enemies/voidScavenger.mjs';
import * as cursedChest from './enemies/cursedChest.mjs';
import * as zombieAlpha from './minibosses/zombieAlpha.mjs';
import * as bloodGargoyle from './minibosses/bloodGargoyle.mjs';
import * as mobileHive from './minibosses/mobileHive.mjs';
import * as broodMatriarch from './minibosses/broodMatriarch.mjs';
import * as phalanxLeader from './minibosses/phalanxLeader.mjs';
import * as siegeCaptain from './minibosses/siegeCaptain.mjs';
import * as artilleryMech from './minibosses/artilleryMech.mjs';
import * as fireIncinerator from './minibosses/fireIncinerator.mjs';
import * as seismicSmasher from './minibosses/seismicSmasher.mjs';
import * as rustColossus from './minibosses/rustColossus.mjs';
import * as highOccultist from './minibosses/highOccultist.mjs';
import * as runicWarden from './minibosses/runicWarden.mjs';
import * as spectralStalker from './minibosses/spectralStalker.mjs';
import * as quantumSlicer from './minibosses/quantumSlicer.mjs';
import * as voidPrecursor from './minibosses/voidPrecursor.mjs';
import * as chaosHerald from './minibosses/chaosHerald.mjs';

export const CUSTOM_ENEMY_RENDERERS = {
  ZOMBIE: zombie,
  EXPLODER: exploder,
  GRAVE_GORGON: graveGorgon,
  BAT: bat,
  TRAIL_CRAWLER: trailCrawler,
  STALKER: stalker,
  SPLITTER: splitter,
  SPLITTER_MINI: splitterMini,
  CRYPT_WEAVER: cryptWeaver,
  PLAGUE_APOTHECARY: plagueApothecary,
  SHIELDED: shielded,
  CHAIN_FLAYER: chainFlayer,
  MAIDEN_THORNS: maidenThorns,
  DULLAHAN_VANGUARD: dullahanVanguard,
  SHOOTER: shooter,
  FORGE_PYREGUARD: forgePyreguard,
  GOLEM: golem,
  BASALT_GARGOYLE: basaltGargoyle,
  NECRO: necro,
  TOLL_BELLRINGER: tollBellringer,
  RUNE_SCRIBE: runeScribe,
  SNIPER_CULTIST: sniperCultist,
  MIRROR_BANSHEE: mirrorBanshee,
  VOID_SCAVENGER: voidScavenger,
  CURSED_CHEST: cursedChest,
};

export const CUSTOM_MINIBOSS_RENDERERS = {
  ZOMBIE_ALPHA: zombieAlpha,
  BLOOD_GARGOYLE: bloodGargoyle,
  MOBILE_HIVE: mobileHive,
  BROOD_MATRIARCH: broodMatriarch,
  PHALANX_LEADER: phalanxLeader,
  SIEGE_CAPTAIN: siegeCaptain,
  ARTILLERY_MECH: artilleryMech,
  FIRE_INCINERATOR: fireIncinerator,
  SEISMIC_SMASHER: seismicSmasher,
  RUST_COLOSSUS: rustColossus,
  HIGH_OCCULTIST: highOccultist,
  RUNIC_WARDEN: runicWarden,
  SPECTRAL_STALKER: spectralStalker,
  QUANTUM_SLICER: quantumSlicer,
  VOID_PRECURSOR: voidPrecursor,
  CHAOS_HERALD: chaosHerald,
};
