const fs=require('fs');const SC=eval(fs.readFileSync(__dirname+'/tajak.js','utf8')+';SC');
const n=v=>String(v).replace(/^(-?)\./,'$10.');const hx=c=>'0x'+c.slice(1).toUpperCase();const rgb=c=>'0x'+c.split(',').map(v=>(+v).toString(16).padStart(2,'0')).join('').toUpperCase();
const pl=a=>'['+a.map(([x,h])=>`(${n(x)}, ${n(h)})`).join(', ')+']';
const ridge=r=>{let s=`        Ridge(y: ${n(r.y)}, waves: [${r.w.map(([a,b,c])=>`Wave(height: ${n(a)}, turns: ${n(b)}, from: ${n(c)})`).join(', ')}],\n              color: ${hx(r.c)}, mist: ${n(r.m)}`;
 if(r.f)s+=`, mirrored: ${n(r.f)}`;if(r.s)s+=', sharp: true';if(r.lit)s+=`, slope: ${rgb(r.lit)}`;if(r.rim)s+=`, rim: ${rgb(r.rim)}`;if(r.rc)s+=`, rimAt: ${n(r.rc)}`;
 if(r.p)s+=`,\n              pines: ${pl(r.p)}, pine: ${hx(r.pc)}`;if(r.hut)s+=`, house: ${n(r.hut)}`;if(r.smoke)s+=', smoke: true';return s+')'};
let o='';const names={dusk:['dusk','Ma: the sun going down between coloured hills, a tiny house with a smoking chimney in the pines.'],peaks:['peaks','Terhelés: sharp ridges against a coral evening.'],lake:['lake','Regeneráció: a still lake, reeds and pines on its near shore.'],night:['night','Alvás: a violet night, the moon, a shooting star, fireflies.']};
for(const k in SC){const S=SC[k];let a=[`height: ${S.h}`,`sky: [${S.sky.map(([y,c])=>`(${y}, ${hx(c)})`).join(', ')}]`];
 a.push(`light: Light(x: ${n(S.light[1])}, y: ${n(S.light[2])}, radius: ${n(S.light[3])}, color: ${rgb(S.light[0])}, strength: ${n(S.light[4])})`);
 if(S.sun)a.push(`sun: Light(x: ${n(S.sun[0])}, y: ${n(S.sun[1])}, radius: ${n(S.sun[2])}, color: ${rgb(S.sun[3])}, strength: ${n(S.sun[4])})`);
 if(S.moon)a.push(`moon: (${n(S.moon[0])}, ${n(S.moon[1])}, ${n(S.moon[2])})`);
 if(S.stars)a.push(`stars: ${S.stars}, starsTo: ${S.starH}`+(k=='dusk'?'':', starsClear: true'));
 if(S.clouds)a.push(`clouds: [${S.clouds.map(c=>`Cloud(x: ${n(c[0])}, y: ${n(c[1])}, width: ${n(c[2])}, height: ${n(c[3])}, strength: ${n(+(c[4]*2).toFixed(3))})`).join(',\n                 ')}], cloud: ${rgb(S.cc||'214,236,236')}`);
 if(S.birds)a.push(`birds: [${S.birds.map(b=>`(${b.map(n).join(', ')})`).join(', ')}]`);
 if(S.shoot)a.push(`shooting: (${S.shoot.map(n).join(', ')})`);if(S.band)a.push('milkyWay: true');
 if(S.mc)a.push(`haze: ${rgb(S.mc)}`);
 a.push(`ridges: ${names[k][0]}Hills`);
 if(S.water)a.push(`water: Water(from: ${S.water[0]}, to: ${S.water[1]}, top: ${hx(S.water[2])}, bottom: ${hx(S.water[3])}, glint: ${n(S.glint)})`);
 if(S.near)a.push(`near: ${names[k][0]}Shore`);if(S.reeds)a.push('reeds: true');if(S.flies)a.push(`fireflies: ${S.flies}`);
 o+=`\n    /// ${names[k][1]}\n    static let ${names[k][0]} = PCLandscapeDrawing(\n        ${a.join(',\n        ')})\n    private static let ${names[k][0]}Hills: [Ridge] = [\n${S.ridges.map(ridge).join(',\n')},\n    ]\n`+(S.near?`    private static let ${names[k][0]}Shore: [Ridge] = [\n${S.near.map(ridge).join(',\n')},\n    ]\n`:'')}
fs.writeFileSync(process.argv[2],`import SwiftUI

// ATLAS · Porcelán — what each landscape is made of. Exported from the drawing the owner approved (2026-12-31,
// \`docs/superpowers/research/atlas-tajak/tajak.js\`); \`PCLandscape.swift\` paints it. x = a share of the width, y = points
// from the drawing's top, colours are 0xRRGGBB.

extension PCLandscapeDrawing {${o}}
`)
