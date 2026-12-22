import * as THREE from 'three';
import { LOOKS, type Look } from './defs';

/** 空・霧・光・地面。見た目(Look)を差し替えても、街のタイルは読み込み直さない。 */
export function createWorld() {
  const scene = new THREE.Scene();
  const topColor = new THREE.Color(), horColor = new THREE.Color();
  const sky = new THREE.Mesh(
    new THREE.SphereGeometry(8000, 24, 16),
    new THREE.ShaderMaterial({
      side: THREE.BackSide, depthWrite: false, fog: false,
      uniforms: { top: { value: topColor }, hor: { value: horColor } },
      vertexShader: 'varying vec3 p;void main(){p=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
      fragmentShader: 'uniform vec3 top,hor;varying vec3 p;void main(){float h=clamp(normalize(p).y*1.6,0.,1.);gl_FragColor=vec4(mix(hor,top,pow(h,.7)),1.);}',
    }),
  );
  sky.renderOrder = -1;
  const ground = new THREE.Mesh(new THREE.CircleGeometry(6000, 48), new THREE.MeshLambertMaterial());
  ground.rotation.x = -Math.PI / 2; ground.position.y = -0.3;
  const fog = new THREE.Fog('#ffffff', 600, 3200);
  const hemi = new THREE.HemisphereLight();
  const sun = new THREE.DirectionalLight();
  scene.fog = fog;
  scene.add(sky, ground, hemi, sun);

  let index = 0;
  function applyLook(i: number) {
    index = ((i % LOOKS.length) + LOOKS.length) % LOOKS.length;
    const l: Look = LOOKS[index];
    topColor.set(l.sky[0]); horColor.set(l.sky[1]);
    (ground.material as THREE.MeshLambertMaterial).color.set(l.ground);
    fog.color.set(l.fog); fog.near = l.fogNear; fog.far = l.fogFar;
    hemi.color.set(l.hemi[0]); hemi.groundColor.set(l.hemi[1]); hemi.intensity = l.hemi[2];
    sun.color.set(l.sun); sun.intensity = l.sunI;
    sun.position.set(...l.sunDir).multiplyScalar(1000);
    return l;
  }
  applyLook(0);
  return {
    scene,
    applyLook,
    nextLook: () => applyLook(index + 1),
    get look() { return LOOKS[index]; },
    /** 空と地面はカメラについてくる(縁が見えないように) */
    follow(p: THREE.Vector3) { sky.position.copy(p); ground.position.x = p.x; ground.position.z = p.z; },
  };
}
