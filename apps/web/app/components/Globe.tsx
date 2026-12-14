// 地球仪：用 globe.gl（GitHub: vasturiano/globe.gl，底层 three-globe）渲染真实地球。
// 贴图是 NASA 蓝色弹珠 + 地形凹凸；经纬度由库按球面投影落点，红点就压在那个国家上。
// 白底、可拖拽旋转、滚轮缩放、点红点筛该国。globe.gl 里有 window 引用，只能在浏览器里动态载入。
import { useEffect, useRef, useState } from "react";
import type { GlobeInstance } from "globe.gl";

export interface GeoPoint {
  code: string;
  name: string;
  count: number;
  lat: number;
  lon: number;
}

interface Props {
  points: GeoPoint[];
  selected: string | null;
  onSelect: (code: string | null) => void;
  total: number;
  /** 传 "fill" 时铺满父容器（整页地球），否则用固定像素高。 */
  height?: number | "fill";
}

interface PointDatum extends GeoPoint {
  isSelected: boolean;
}

export function Globe({ points, selected, onSelect, total, height = 470 }: Props) {
  const fill = height === "fill";
  const wrapRef = useRef<HTMLDivElement | null>(null);
  const mountRef = useRef<HTMLDivElement | null>(null);
  const globeRef = useRef<GlobeInstance | null>(null);
  const applyRef = useRef<((pts: GeoPoint[], sel: string | null) => void) | null>(null);
  const [ready, setReady] = useState(false);
  const dataRef = useRef({ points, selected, onSelect });
  dataRef.current = { points, selected, onSelect };

  useEffect(() => {
    const wrap = wrapRef.current;
    const mount = mountRef.current;
    if (!wrap || !mount) return;
    let alive = true;
    let teardown: (() => void) | null = null;

    void (async () => {
      const { default: GlobeGL } = await import("globe.gl");
      if (!alive) return;
      const g = new GlobeGL(mount, { rendererConfig: { antialias: true, alpha: true } });
      globeRef.current = g;

      g.globeImageUrl("/earth-blue-marble.jpg")
        .bumpImageUrl("/earth-topology.png")
        .backgroundColor("rgba(0,0,0,0)")
        .showAtmosphere(true)
        .atmosphereColor("#8fb6dd")
        .atmosphereAltitude(0.16)
        .pointLat((d: object) => (d as PointDatum).lat)
        .pointLng((d: object) => (d as PointDatum).lon)
        .pointAltitude((d: object) => ((d as PointDatum).isSelected ? 0.03 : 0.012))
        .pointRadius((d: object) => {
          const p = d as PointDatum;
          const maxCount = Math.max(1, ...dataRef.current.points.map((x) => x.count));
          return 0.55 + Math.sqrt(p.count / maxCount) * 0.9;
        })
        .pointColor((d: object) => ((d as PointDatum).isSelected ? "#ff9b1a" : "#f2261a"))
        .pointsMerge(false)
        .pointLabel((d: object) => {
          const p = d as PointDatum;
          return `<div style="font:500 12px/1.3 -apple-system,Segoe UI,sans-serif;background:#111;color:#fff;padding:4px 7px;border-radius:6px;white-space:nowrap">${p.name} · ${p.count} 条</div>`;
        })
        .onPointClick((d: object) => {
          const p = d as PointDatum;
          dataRef.current.onSelect(dataRef.current.selected === p.code ? null : p.code);
        })
        .ringColor(() => "rgba(242,38,26,0.55)")
        .ringMaxRadius(2.6)
        .ringPropagationSpeed(1.2)
        .ringRepeatPeriod(1600)
        .pointOfView({ lat: 26, lng: 104, altitude: 1.75 }, 0);

      // 数据要在球建好之后立刻灌进去：首屏那些点不能等 React 再触发一次 effect
      const applyData = (pts: GeoPoint[], sel: string | null) => {
        g.pointsData(pts.map((p) => ({ ...p, isSelected: p.code === sel })));
        g.ringsData(pts.filter((p) => p.count >= 10).slice(0, 10).map((p) => ({ lat: p.lat, lng: p.lon })));
      };
      applyRef.current = applyData;
      applyData(dataRef.current.points, dataRef.current.selected);

      const controls = g.controls();
      controls.autoRotate = true;
      controls.autoRotateSpeed = 0.25;
      controls.enableDamping = true;
      controls.dampingFactor = 0.08;
      controls.minDistance = 160;
      controls.maxDistance = 480;
      controls.rotateSpeed = 0.5;

      const fit = () => {
        const w = wrap.clientWidth;
        const h = fill ? wrap.clientHeight : Number(height);
        if (w > 0 && h > 0) g.width(w).height(h);
      };
      fit();
      const observer = new ResizeObserver(fit);
      observer.observe(wrap);

      // 贴图异步解码：先补画几帧，别让首屏空白
      const draw = () => g.renderer().render(g.scene(), g.camera());
      for (const delay of [60, 250, 700, 1500]) setTimeout(draw, delay);

      // 拖拽时停自转，松手两秒后再转
      let resume: ReturnType<typeof setTimeout> | null = null;
      const pause = () => {
        controls.autoRotate = false;
        if (resume) clearTimeout(resume);
        resume = setTimeout(() => { controls.autoRotate = true; }, 2200);
      };
      const dom = mount.querySelector("canvas");
      dom?.addEventListener("pointerdown", pause);

      setReady(true);
      teardown = () => {
        observer.disconnect();
        if (resume) clearTimeout(resume);
        dom?.removeEventListener("pointerdown", pause);
        g._destructor();
        globeRef.current = null;
      };
    })();

    return () => {
      alive = false;
      teardown?.();
    };
  }, [height, fill]);

  // 数据 / 选中项变化：只换图层数据，不重建地球
  useEffect(() => {
    applyRef.current?.(points, selected);
  }, [points, selected]);

  return (
    <div
      ref={wrapRef}
      className={`relative overflow-hidden ${fill ? "h-full w-full" : "rounded-2xl"}`}
      style={{ height: fill ? "100%" : height }}
    >
      {/* globe.gl 会往这个空 div 里塞 canvas，交给它独占，React 不碰它的子节点 */}
      <div ref={mountRef} className="absolute inset-0" />
      {!ready && <div className="absolute inset-0 grid place-items-center text-[12px] text-ink-4">地球加载中…</div>}
      <div className="pointer-events-none absolute bottom-3 left-1/2 -translate-x-1/2 whitespace-nowrap text-[10.5px] text-ink-4">
        拖动旋转 · 滚轮缩放 · 点红点看该国 · 共 {total} 条热点
      </div>
    </div>
  );
}