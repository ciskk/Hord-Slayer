/**
 * love-app/tools/skins/index.mjs
 * Registry of redesigned Neo-Arcane / Gothic Ink creature skins inside love-app/.
 * Merged over legacy /src/ renderers by bake_horde_atlases.mjs and bake_bestiary_hd_atlas.mjs.
 */

import * as zombie from './enemies/zombie.mjs';
import * as exploder from './enemies/exploder.mjs';
import * as graveGorgon from './enemies/graveGorgon.mjs';
import * as bat from './enemies/bat.mjs';
import * as zombieAlpha from './minibosses/zombieAlpha.mjs';
import * as bloodGargoyle from './minibosses/bloodGargoyle.mjs';
import * as mobileHive from './minibosses/mobileHive.mjs';

export const CUSTOM_ENEMY_RENDERERS = {
  ZOMBIE: zombie,
  EXPLODER: exploder,
  GRAVE_GORGON: graveGorgon,
  BAT: bat,
};

export const CUSTOM_MINIBOSS_RENDERERS = {
  ZOMBIE_ALPHA: zombieAlpha,
  BLOOD_GARGOYLE: bloodGargoyle,
  MOBILE_HIVE: mobileHive,
};
