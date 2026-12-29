// Der große Fisch (Motiv für F)
function fisch() {
const wave=(y,a,ph)=>{let d=`M-20,${H+20} L-20,${y}`;for(let k=0;k<7;k++){const s=(k+ph)%2?1:-1;d+=` q155,${s*a} 310,0`}return d+` L${W+40},${H+20} Z`};
const blob=ell;
// Wasser in Wellenbändern
add('hellblau',`M-20,-20 H${W+20} V${H+20} H-20 Z`);
add('blau',wave(320,60,0));add('hellblau',wave(545,70,1));add('blau',wave(925,70,0));add('hellblau',wave(1130,50,1));
// Algen: geschwungene Blätter mit Spitze
function leaf(x,y,h,w,sw){const L=[],Q=[],n=24;for(let i=0;i<=n;i++){const t=i/n,cx=x+sw*Math.sin(t*5.2)*(0.35+t),ww=w*(1-t)**0.55*(0.75+0.5*Math.sin(t*3));L.push([cx-ww,y-h*t]);Q.unshift([cx+ww,y-h*t])}
 const p=[...L,...Q];let d=`M${p[0]}`;for(let i=1;i<p.length-1;i++)d+=` Q${p[i]} ${(p[i][0]+p[i+1][0])/2},${(p[i][1]+p[i+1][1])/2}`;return d+` L${p.at(-1)} Z`}
add('grün',leaf(150,1370,760,52,38));add('grün',leaf(345,1390,480,50,-34));
add('grün',leaf(1745,1370,640,52,-36));add('grün',leaf(1560,1390,340,50,30));
// Großer Fisch
const BODY='M400,715 C500,470 750,370 970,392 C1150,410 1270,560 1325,665 C1335,695 1335,735 1325,765 C1255,905 1130,1025 950,1032 C740,1040 500,950 400,715 Z';
const TAIL='M1290,700 C1400,600 1490,470 1640,425 C1700,540 1610,640 1580,715 C1620,800 1705,900 1640,1010 C1500,965 1400,840 1290,740 Z';
const DORS='M690,470 C740,265 970,195 1170,262 C1125,335 1150,430 1190,500 Z', BAUCH='M800,980 C815,1110 950,1185 1085,1150 C1050,1090 1060,1020 1085,960 Z';
add('orange',DORS);add('gelb','M885,180 C850,290 850,400 880,520 L1010,520 C985,400 990,290 1030,180 Z',DORS);
add('gelb',BAUCH);
add('gelb',TAIL);add('orange','M1250,650 C1420,640 1560,560 1720,600 L1720,840 C1560,870 1420,800 1250,790 Z',TAIL);
add('orange',BODY);
const band=(a,b)=>`M${a},330 C${a+95},560 ${a+95},870 ${a},1090 L${b},1090 C${b+95},870 ${b+95},560 ${b},330 Z`;
add('gelb',band(705,840),BODY);add('rot',band(975,1085),BODY);add('gelb',band(1190,1420),BODY);
add('gelb','M850,745 C920,665 1080,690 1130,790 C1060,885 900,880 850,745 Z');
weiss(blob(585,625,72,72));schwarz(blob(572,632,34,34));glanz(blob(560,618,11,11));linie('M452,775 C490,850 560,872 612,846',10);add('rot',blob(690,790,50,42));
// Kleine Fische
const klein=(x,y,s,f1,f2)=>{const X=v=>x+v*s,Y=v=>y+v;add(f2,`M${X(80)},${Y(0)} C${X(130)},${Y(-30)} ${X(170)},${Y(-85)} ${X(215)},${Y(-88)} C${X(195)},${Y(-30)} ${X(195)},${Y(30)} ${X(215)},${Y(88)} C${X(170)},${Y(85)} ${X(130)},${Y(30)} ${X(80)},${Y(0)} Z`);add(f1,`M${X(-140)},${Y(5)} C${X(-90)},${Y(-95)} ${X(50)},${Y(-105)} ${X(115)},${Y(0)} C${X(50)},${Y(105)} ${X(-90)},${Y(100)} ${X(-140)},${Y(5)} Z`);schwarz(blob(X(-72),Y(-22),11,13))};
klein(330,150,1,'rot','gelb');klein(1500,165,-1,'gelb','rot');
// Meeresboden
strahlen('orange', 930, 500, 10, (add('gelb', `M-20,${H+20} V1275 C250,1215 450,1300 760,1262 C1080,1225 1300,1300 1880,1240 V${H+20} Z`), R.at(-1).ds[0]));
// Seestern
{const cx=1250,cy=1310,p=[];for(let i=0;i<10;i++){const a=-Math.PI/2+i*Math.PI/5,r=i%2?62:128;p.push([cx+r*Math.cos(a),cy+r*Math.sin(a)*.93])}
 const m=(a,b)=>[(a[0]+b[0])/2,(a[1]+b[1])/2];let d='M'+m(p[9],p[0]);for(let i=0;i<10;i++)d+=` Q${p[i]} ${m(p[i],p[(i+1)%10])}`;add('rot',d+'Z')}
// Muschel mit Rippen
{const M='M560,1360 C470,1330 440,1230 520,1190 C560,1150 680,1150 720,1190 C800,1230 770,1330 680,1360 Z';add('orange',M);add('rot','M585,1400 L560,1130 L680,1130 L655,1400 Z',M)}
const blasen=[[300,640,34],[345,560,22],[285,490,16],[1420,1080,24],[1465,1010,16]];
blasen.forEach(([x,y,r])=>weiss(blob(x,y,r,r)));
}
