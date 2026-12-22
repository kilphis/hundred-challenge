import * as THREE from 'three';
import { TilesRenderer } from '3d-tiles-renderer';
import { ReorientationPlugin, GLTFExtensionsPlugin, LoadRegionPlugin, SphereRegion } from '3d-tiles-renderer/plugins';
import { DRACOLoader } from 'three/addons/loaders/DRACOLoader.js';
import { PLACE, TILESET, CITY } from './defs';
import { noTexturePlugin, paintTile } from './paint';

const rad = (d: number) => (d * Math.PI) / 180;
const MB = 1024 ** 2;

/** PLATEAU の建物を東京駅が原点・Y上向きになるように置く。読み込む範囲は setCenter で動かす。 */
export function createCity(camera: THREE.Camera, renderer: THREE.WebGLRenderer) {
  const tiles = new TilesRenderer(TILESET);
  // b3dm は CESIUM_RTC(原点のずらし)を使い、Draco 圧縮のタイルもある
  const draco = new DRACOLoader().setDecoderPath(CITY.dracoDecoder);
  tiles.registerPlugin(new GLTFExtensionsPlugin({ rtc: true, dracoLoader: draco, plugins: [noTexturePlugin] }));
  tiles.registerPlugin(new ReorientationPlugin({
    lat: rad(PLACE.lat), lon: rad(PLACE.lon), height: PLACE.groundHeight, recenter: true,
  }));
  tiles.addEventListener('load-model', (e: any) => paintTile(e.scene)); // 質感のかわりに建物ごとの色を焼く

  // 読み込み領域はタイル自身の座標(地心直交)で測る。中心は毎フレーム鳥の位置から入れ直す
  const region = new SphereRegion({ sphere: new THREE.Sphere(new THREE.Vector3(), CITY.radius), mask: true, errorTarget: CITY.errorTarget });
  const loader = new LoadRegionPlugin();
  loader.addRegion(region);
  tiles.registerPlugin(loader);

  tiles.lruCache.maxBytesSize = CITY.cacheMaxMB * MB;
  tiles.lruCache.minBytesSize = CITY.cacheMinMB * MB;
  tiles.setCamera(camera);
  tiles.setResolutionFromRenderer(camera, renderer);
  tiles.errorTarget = CITY.errorTarget;

  const inv = new THREE.Matrix4();
  const local = new THREE.Vector3();
  return {
    tiles,
    /** 世界座標の位置(鳥)を中心に読み込む */
    setCenter(world: THREE.Vector3) {
      tiles.group.updateMatrixWorld();
      inv.copy(tiles.group.matrixWorld).invert();
      region.sphere.center.copy(local.copy(world).applyMatrix4(inv));
    },
    get loadedPercent() { return Math.round(tiles.loadProgress * 100); },
  };
}
