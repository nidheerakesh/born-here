import * as THREE from "three";

/** Hour of the day: colours of the sky, the light and the haze. */
const DAY: [number, string, string, string, number, string, string, number, number][] = [
  // hour, top, horizon, sun colour, sun power, light from above, light from below, its power, lamps
  [5.5, "#27366f", "#f59a7a", "#ffb48a", 0.7, "#7f8fd0", "#6b5a5a", 0.9, 1],
  [6.8, "#4f9fdc", "#ffd9a0", "#ffd2a0", 2.7, "#fff0dc", "#d9b684", 1.7, 0.2],
  [9, "#2f93e0", "#c9ecff", "#fff0d2", 3.5, "#fbf7ee", "#dcc48c", 1.95, 0],
  [13, "#1f86dd", "#bfe9ff", "#fff8e6", 3.8, "#fdf9f0", "#dfca92", 2.0, 0],
  [16.5, "#3f8fd6", "#ffe2a8", "#ffdc9a", 3.4, "#fff2dc", "#dcb67c", 1.85, 0],
  [18.4, "#5a5fb8", "#ff9a5c", "#ff9a58", 2.7, "#f2c6c4", "#b87a62", 1.4, 0.75],
  [19.6, "#2b2f78", "#e0648a", "#ff7a6a", 0.9, "#a99fe0", "#75608a", 1.35, 1],
  [21.5, "#121a4a", "#35408c", "#9db4ff", 0.75, "#8c9df0", "#56609c", 1.45, 1],
  [29.5, "#27366f", "#f59a7a", "#ffb48a", 0.7, "#7f8fd0", "#6b5a5a", 0.9, 1],
];

const a = new THREE.Color(), b = new THREE.Color();

export class Sky {
  group = new THREE.Group();
  sun = new THREE.DirectionalLight("#fff", 3);
  hemi = new THREE.HemisphereLight("#fff", "#888", 1);
  fog = new THREE.Fog("#cfe9ff", 70, 260);
  lamps = 0;
  private dome: THREE.ShaderMaterial;
  private clouds: THREE.InstancedMesh;

  constructor(shadows: number) {
    this.dome = new THREE.ShaderMaterial({
      side: THREE.BackSide, depthWrite: false, fog: false,
      uniforms: { top: { value: new THREE.Color() }, low: { value: new THREE.Color() }, sun: { value: new THREE.Vector3(0, 1, 0) }, sunCol: { value: new THREE.Color() }, night: { value: 0 } },
      vertexShader: "varying vec3 d; void main(){ d = normalize(position); gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.); }",
      fragmentShader: `varying vec3 d; uniform vec3 top, low, sun, sunCol; uniform float night;
        float h(vec3 p){ return fract(sin(dot(p, vec3(12.98,78.23,37.71))) * 43758.5); }
        void main(){
          vec3 n = normalize(d);
          vec3 c = mix(low, top, pow(clamp(n.y * 1.5, 0., 1.), .55));
          float s = max(dot(n, normalize(sun)), 0.);
          c += sunCol * (pow(s, 900.) * 3. + pow(s, 14.) * .22 + pow(s, 3.) * .1) * (1. - night * .75);
          vec3 q = floor(n * 190.);
          c += step(.9975, h(q)) * night * smoothstep(.05, .4, n.y) * .9;
          gl_FragColor = vec4(c, 1.);
          #include <tonemapping_fragment>
          #include <colorspace_fragment>
        }`,
    });
    const dome = new THREE.Mesh(new THREE.SphereGeometry(420, 32, 20), this.dome);
    dome.renderOrder = -1;
    this.group.add(dome, this.hemi, this.sun, this.sun.target);

    this.sun.castShadow = shadows > 0;
    this.sun.shadow.mapSize.set(shadows || 512, shadows || 512);
    this.sun.shadow.bias = -0.0004;
    this.sun.shadow.normalBias = 0.035;
    this.sun.shadow.camera.near = 1;
    this.sun.shadow.camera.far = 170;

    const puff = new THREE.IcosahedronGeometry(1, 2);
    this.clouds = new THREE.InstancedMesh(puff, new THREE.MeshStandardMaterial({ color: "#fff", roughness: 1, emissive: "#fff", emissiveIntensity: 0.32, fog: false }), 84);
    const m = new THREE.Matrix4();
    for (let i = 0; i < 84; i++) {
      const g = Math.floor(i / 7), t = g * 2.4, r = 190 + ((g * 37) % 60), k = i % 7;
      const s = 9 - Math.abs(k - 3) * 1.7 + ((i * 13) % 5) * 0.5;
      m.makeScale(s * 1.35, s * 0.62, s).setPosition(Math.cos(t) * r + (k - 3) * 8.5 * Math.sin(t), 62 + ((g * 29) % 34) + ((i * 7) % 4), Math.sin(t) * r - (k - 3) * 8.5 * Math.cos(t));
      this.clouds.setMatrixAt(i, m);
    }
    this.group.add(this.clouds);
  }

  /** Sets the hour. Shadows are drawn around `focus`, `reach` metres wide. */
  set(hour: number, focus: THREE.Vector3, reach: number, time: number) {
    let h = hour;
    if (h < DAY[0][0]) h += 24;
    let i = 0;
    while (i < DAY.length - 2 && h >= DAY[i + 1][0]) i++;
    const p = DAY[i], q = DAY[i + 1], t = THREE.MathUtils.smoothstep(h, p[0], q[0]);
    const mix = (n: number, to: THREE.Color) => to.copy(a.set(p[n] as string)).lerp(b.set(q[n] as string), t);
    const num = (n: number) => THREE.MathUtils.lerp(p[n] as number, q[n] as number, t);
    const u = this.dome.uniforms;
    mix(1, u.top.value); mix(2, u.low.value); mix(3, u.sunCol.value);
    mix(3, this.sun.color); this.sun.intensity = num(4);
    mix(5, this.hemi.color); mix(6, this.hemi.groundColor); this.hemi.intensity = num(7) * 1.45;
    this.lamps = num(8);
    this.fog.color.copy(u.low.value).lerp(u.top.value, 0.18);
    const night = h > 20 || h < 5.6 ? 1 : h > 19 ? h - 19 : 0;
    u.night.value = night;
    (this.clouds.material as THREE.MeshStandardMaterial).emissive.copy(u.low.value);
    // The sun goes from left to right behind the camera's usual side. At night the moon takes over.
    const day = THREE.MathUtils.clamp((h - 5.2) / 14.4, 0, 1), arc = (day - 0.5) * 2.5;
    const dir = night > 0.6 ? new THREE.Vector3(-0.5, 0.75, 0.55) : new THREE.Vector3(Math.sin(arc) * 1.05, Math.cos(arc) * 0.85 + 0.12, 0.62);
    dir.normalize();
    u.sun.value.copy(dir);
    this.sun.target.position.copy(focus);
    this.sun.position.copy(focus).addScaledVector(dir, 80);
    const s = this.sun.shadow.camera;
    if (s.right !== reach) { s.left = -reach; s.right = reach; s.top = reach; s.bottom = -reach; s.updateProjectionMatrix(); }
    this.clouds.rotation.y = time * 0.0035;
    this.group.children[0].position.set(focus.x, 0, focus.z);
  }
}
