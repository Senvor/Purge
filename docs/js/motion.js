/* Purge site motion. Runs only when html.anim is set (motion allowed, JS on).
   Everything it animates is already visible and correct in the HTML without it. */
(function(){
  var root=document.documentElement;
  if(!root.classList.contains("anim")||!window.gsap||!window.ScrollTrigger){root.classList.remove("anim");return}
  window.__motion=true;
  gsap.registerPlugin(ScrollTrigger);
  var $=function(s,c){return (c||document).querySelector(s)},$$=function(s,c){return Array.prototype.slice.call((c||document).querySelectorAll(s))};
  var mm=gsap.matchMedia();
  var fine=matchMedia("(hover:hover) and (pointer:fine)").matches;
  var R=function(a,b){return a+Math.random()*(b-a)};
  function el(tag,cls,html){var e=document.createElement(tag);if(cls)e.className=cls;if(html!=null)e.innerHTML=html;return e}

  /* ---------- icons ---------- */
  var IC={
    file:'<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"><path d="M4 1.8h5l3 3v9.4H4zM9 1.8v3h3"/></svg>',
    folder:'<svg viewBox="0 0 16 16" fill="currentColor"><path d="M1.5 3.6h4.6l1.5 1.6h6.9v8.2h-13z" opacity=".9"/></svg>',
    bin:'<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M3 4.5h10M6.5 4.5V3h3v1.5M4.3 6.5l.7 7.5h6l.7-7.5"/></svg>',
    check:'<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3.5 8.5l3 3 6-6.5"/></svg>',
    shield:'<svg viewBox="0 0 16 16" fill="currentColor"><path d="M8 1.2l5.6 2v4.4c0 3.5-2.4 6-5.6 7.1C4.8 13.6 2.4 11.1 2.4 7.6V3.2z"/><path d="M5.6 8.2l1.7 1.7 3.2-3.4" fill="none" stroke="#fff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    lock:'<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><rect x="3.6" y="7.2" width="8.8" height="6.6" rx="1.6" fill="currentColor" stroke="none"/><path d="M5.6 7.2V5.4a2.4 2.4 0 014.8 0v1.8"/></svg>'
  };

  /* ---------- masked line reveals ---------- */
  function splitLines(h){
    var orig=h.innerHTML,parts=[];
    Array.prototype.slice.call(h.childNodes).forEach(function(n){
      if(n.nodeType===3){n.nodeValue.split(/(\s+)/).forEach(function(t){if(!t)return;if(/^\s+$/.test(t))parts.push(null);else{var s=el("span","w");s.textContent=t;parts.push(s)}})}
      else{var s=el("span","w");s.appendChild(n.cloneNode(true));parts.push(s)}
    });
    h.textContent="";parts.forEach(function(p){h.appendChild(p||document.createTextNode(" "))});
    var lines=[],top=null,cur;
    $$(":scope>.w",h).forEach(function(w){var t=w.offsetTop;if(top===null||Math.abs(t-top)>4){cur=[];lines.push(cur);top=t}cur.push(w)});
    h.textContent="";
    var inners=lines.map(function(ws){var m=el("span","ln-m"),i=el("span","ln-i");ws.forEach(function(w,j){i.appendChild(w);if(j<ws.length-1)i.appendChild(document.createTextNode(" "))});m.appendChild(i);h.appendChild(m);return i});
    return {inners:inners,revert:function(){h.innerHTML=orig}};
  }
  function reveal(h,delay,after){
    var s=splitLines(h);
    gsap.set(s.inners,{yPercent:118,rotation:2.5,transformOrigin:"0% 100%"});
    h.style.visibility="visible";
    return function(){
      gsap.to(s.inners,{yPercent:0,rotation:0,duration:1.15,ease:"expo.out",stagger:.085,delay:delay||0,onComplete:function(){s.revert();after&&after()}});
    };
  }

  /* ---------- odometer ---------- */
  function odometer(node,text){
    var sr=el("span","sr");sr.textContent=node.textContent;
    node.textContent="";node.appendChild(sr);
    var box=el("span","odo");box.setAttribute("aria-hidden","true");node.appendChild(box);
    var strips=[];
    text.split("").forEach(function(ch){
      if(/\d/.test(ch)){var c=el("span","odo-c"),s=el("span","odo-s");for(var k=0;k<20;k++){s.appendChild(el("span",null,String(k%10)))}c.appendChild(s);box.appendChild(c);strips.push([s,+ch])}
      else box.appendChild(document.createTextNode(ch));
    });
    return function(delay){strips.forEach(function(p,i){gsap.fromTo(p[0],{yPercent:0},{yPercent:-(10+p[1])*5,duration:1.3+i*.18,ease:"expo.out",delay:delay||0})})};
  }

  function start(){
    /* Hero headline, then the underline draws, then the three checks draw. */
    var h1=$("h1");
    var playH1=reveal(h1,.05,function(){requestAnimationFrame(function(){h1.classList.add("drawn")})});
    playH1();
    $$(".facts path").forEach(function(p,i){var L=p.getTotalLength();gsap.fromTo(p,{strokeDasharray:L,strokeDashoffset:L},{strokeDashoffset:0,duration:.6,ease:"power3.inOut",delay:.9+i*.14})});

    /* Section headlines: masked lines when they come up. */
    $$(".drives h2,section .head h2,.closer h2").forEach(function(h){
      var go=reveal(h,0);
      ScrollTrigger.create({trigger:h,start:"top 88%",once:true,onEnter:go});
    });

    magnetic();
    drives();
    sorting();
    steps();
    changelog();
    mm.add("(min-width:981px)",function(){
      gsap.to(".hero .term",{yPercent:-5,ease:"none",scrollTrigger:{trigger:".hero",start:"top top",end:"bottom top",scrub:true}});
    });
    anchors();
  }

  /* ---------- hero: junk tray synced to the terminal run ---------- */
  var tray=$("#tray"),pile=$("#pile"),binEl=$("#bin"),binS=$("#bin-s"),lid=binEl&&binEl.querySelector(".lid"),chips={},folders=0;
  function flip(fn){
    var kids=$$(".chip",pile),before=kids.map(function(k){return k.getBoundingClientRect().left});
    fn();
    kids.forEach(function(k,i){if(!k.isConnected)return;var dx=before[i]-k.getBoundingClientRect().left;if(Math.abs(dx)>.5)gsap.fromTo(k,{x:dx},{x:0,duration:.7,ease:"back.out(1.6)",overwrite:"auto"})});
  }
  function addChip(id,type,label,size){
    var c=el("span","chip "+type,(type==="folder"?IC.folder:type==="lock"?IC.shield:IC.file)+"<span>"+label+"</span>"+(size?"<small>"+size+"</small>":""));
    chips[id]=c;
    flip(function(){pile.appendChild(c)});
    gsap.fromTo(c,{y:-34,rotation:R(-14,14),scale:.7},{y:0,rotation:0,scale:1,duration:.75,ease:"back.out(2.2)"});
  }
  function ghost(c){
    var r=c.getBoundingClientRect(),t=tray.getBoundingClientRect(),g=c.cloneNode(true);
    g.classList.add("ghost");g.style.left=(r.left-t.left)+"px";g.style.top=(r.top-t.top)+"px";g.style.width=r.width+"px";
    tray.appendChild(g);flip(function(){c.remove()});return {g:g,x:r.left-t.left,y:r.top-t.top,w:r.width,h:r.height};
  }
  /* Deleted for good: the chip crushes and breaks into bits that fall out of the tray. */
  function shatter(id){
    var c=chips[id];if(!c||!c.isConnected)return;delete chips[id];
    var o=ghost(c),g=o.g,warm=c.classList.contains("temp")||c.classList.contains("cache");
    var tl=gsap.timeline({onComplete:function(){g.remove()}});
    tl.to(g,{scaleX:1.08,scaleY:.82,duration:.12,ease:"power2.out"}).to(g,{scale:0,rotation:R(-8,8),duration:.22,ease:"back.in(2)"});
    for(var k=0;k<14;k++){
      var b=el("i","bit"+(warm&&k%3?" w":""));tray.appendChild(b);
      var bx=o.x+R(.1,.9)*o.w,by=o.y+R(.2,.8)*o.h;gsap.set(b,{x:bx,y:by});
      (function(b){tl.to(b,{keyframes:{y:[by,by-R(12,34),by+R(50,90)],easeEach:"none"},x:bx+R(-46,46),rotation:R(-260,260),scale:R(.3,.7),duration:R(.7,1),ease:"power1.in",onComplete:function(){b.remove()}},.12)})(b);
    }
  }
  /* Recoverable: the folder arcs into the Recycle Bin, the lid flips, the bin takes the hit. */
  function toBin(id){
    var c=chips[id];if(!c||!c.isConnected)return;delete chips[id];
    var o=ghost(c),g=o.g,t=tray.getBoundingClientRect(),br=binEl.querySelector("svg").getBoundingClientRect();
    var dx=br.left-t.left+br.width/2-(o.x+o.w/2),dy=br.top-t.top+br.height*.55-(o.y+o.h/2);
    var tl=gsap.timeline({onComplete:function(){g.remove()}});
    tl.to(g,{scale:1.08,y:-4,boxShadow:"0 14px 24px -10px rgba(14,27,23,.35)",duration:.22,ease:"power2.out"},0)
      .to(lid,{rotation:-42,y:-3,duration:.3,ease:"back.out(3)"},.12)
      .to(g,{x:dx,duration:.78,ease:"power2.inOut"},.22)
      .to(g,{keyframes:{y:[-4,Math.min(-64,dy-60),dy],easeEach:"sine.inOut"},duration:.78},.22)
      .to(g,{scale:.16,rotation:R(14,26),duration:.78,ease:"power3.in"},.22)
      .add(function(){folders++;binS.textContent=folders+(folders>1?" folders":" folder");gsap.fromTo(binS,{yPercent:100},{yPercent:0,duration:.6,ease:"expo.out"})},.96)
      .fromTo(binEl.querySelector("svg"),{scaleY:.8,scaleX:1.14},{scaleY:1,scaleX:1,duration:.8,ease:"elastic.out(1.1,.35)",transformOrigin:"50% 100%"},.98)
      .to(lid,{rotation:0,y:0,duration:.7,ease:"elastic.out(1,.4)"},1);
  }
  function keep(id){var c=chips[id];if(!c)return;c.classList.add("kept");c.querySelector("svg").outerHTML=IC.check;gsap.fromTo(c,{scale:.88},{scale:1,duration:.6,ease:"elastic.out(1,.45)"})}
  var RULES=[
    [/^Step 1 of 4/,function(){addChip("t1","temp","%TEMP%");setTimeout(function(){addChip("t2","temp","C:\\Windows\\Temp")},160)}],
    [/^Step 2 of 4/,function(){shatter("t1");setTimeout(function(){shatter("t2")},120)}],
    [/D:\\Temp has/,function(){addChip("dT","temp","D:\\Temp","2.06 GB")}],
    [/Recycle Bin on D: holds/,function(){addChip("bD","temp","Bin on D:","812 MB")}],
    [/E:\\tmp has/,function(){addChip("eT","temp","E:\\tmp","717 MB")}],
    [/Clearing old files in D:/,function(){shatter("dT")}],
    [/Clearing old files in E:/,function(){shatter("eT")}],
    [/Emptied: 812/,function(){shatter("bD")}],
    [/Checking .*AppData\\Local$/,function(){addChip("f1","folder","OldGameLauncher")}],
    [/Checking .*AppData\\Roaming$/,function(){addChip("f2","folder","VideoEditorTrial")}],
    [/Moving to Recycle Bin: OldGameLauncher/,function(){toBin("f1")}],
    [/Moving to Recycle Bin: VideoEditorTrial/,function(){toBin("f2")}],
    [/hiberfil\.sys/,function(){addChip("hb","temp","hiberfil.sys","6.32 GB")}],
    [/^  Kept\./,function(){keep("hb")}],
    [/npm cache: 1\.21 GB$/,function(){addChip("np","cache","npm-cache","1.21 GB")}],
    [/^  Clearing\. This can take/,function(){shatter("np")}],
    [/Android emulators/,function(){addChip("av","lock","AVDs","8.4 GB")}]
  ];
  window.PurgeTray={
    reset:function(){pile.textContent="";$$(".ghost,.bit",tray).forEach(function(n){n.remove()});chips={};folders=0;binS.textContent="empty"},
    line:function(txt){RULES.forEach(function(r){if(r[0].test(txt))r[1]()})},
    done:function(){binS.textContent="5.64 GB to empty";gsap.fromTo(binS,{yPercent:100},{yPercent:0,duration:.8,ease:"expo.out"})},
    final:function(){}
  };

  /* ---------- magnetic download buttons ---------- */
  function magnetic(){
    if(!fine)return;
    $$(".btn.go").forEach(function(b){
      var ic=b.querySelector("svg"),xt=gsap.quickTo(b,"x",{duration:.45,ease:"power3"}),yt=gsap.quickTo(b,"y",{duration:.45,ease:"power3"}),ix=gsap.quickTo(ic,"x",{duration:.5,ease:"power3"}),iy=gsap.quickTo(ic,"y",{duration:.5,ease:"power3"});
      b.classList.add("mag");
      b.addEventListener("pointermove",function(e){var r=b.getBoundingClientRect(),mx=e.clientX-r.left-r.width/2,my=e.clientY-r.top-r.height/2;xt(mx*.22);yt(my*.32);ix(mx*.08);iy(my*.14)});
      b.addEventListener("pointerleave",function(){gsap.to(b,{x:0,y:0,duration:1.1,ease:"elastic.out(1,.32)",overwrite:true});gsap.to(ic,{x:0,y:0,duration:1.1,ease:"elastic.out(1,.32)",overwrite:true})});
      b.addEventListener("pointerdown",function(){gsap.to(b,{scale:.95,duration:.12,ease:"power2.out"})});
      b.addEventListener("pointerup",function(){gsap.to(b,{scale:1,duration:.7,ease:"elastic.out(1.2,.35)"})});
    });
  }

  /* ---------- drive bars: junk drains out, free space springs open ---------- */
  function drives(){
    var rows=$$(".bar-row"),tl=gsap.timeline({paused:true});
    rows.forEach(function(r,ri){
      var fr=r.querySelector(".freed"),gb=(+r.dataset.after)-(+r.dataset.before),amt=r.querySelector(".amt b");
      fr.classList.add("split");fr.innerHTML='<i class="fr"></i><i class="jk"></i>';
      var stripe=fr.querySelector(".fr"),junk=fr.querySelector(".jk");
      gsap.set(stripe,{scaleX:0});
      var spill=el("span","spill");spill.setAttribute("aria-hidden","true");r.appendChild(spill);
      var roll=odometer(amt,"+"+gb.toFixed(2)+" GB");
      var n=Math.max(4,Math.min(18,Math.round(gb*4))),bits=[];
      for(var k=0;k<n;k++){var b=el("i",k%4===0?"blk m":"blk");spill.appendChild(b);bits.push(b)}
      var at=ri*.32;
      tl.add(function(){
        var rr=r.getBoundingClientRect(),fb=fr.getBoundingClientRect();
        bits.forEach(function(b,k){
          var x0=fb.left-rr.left+R(0,Math.max(2,fb.width-6)),y0=fb.top-rr.top+R(1,fb.height-7);
          gsap.fromTo(b,{x:x0,y:y0,scale:1,rotation:0,autoAlpha:1},{keyframes:{y:[y0,y0-R(22,58),y0+R(30,70)],easeEach:"none"},x:x0+R(24,150),rotation:R(-200,200),scale:R(.35,.8),duration:R(.8,1.15),ease:"power1.in",delay:k*.035,
            onComplete:function(){gsap.set(b,{autoAlpha:0})}});
        });
      },at);
      tl.to(junk,{scaleX:0,transformOrigin:"100% 50%",duration:n*.035+.35,ease:"power2.in"},at)
        .to(stripe,{scaleX:1,transformOrigin:"0% 50%",duration:1.1,ease:"elastic.out(1,.42)"},at+n*.035+.15)
        .fromTo(r.querySelector(".track"),{scaleY:1},{scaleY:1.5,duration:.14,yoyo:true,repeat:1,ease:"power2.out"},at+n*.035+.15)
        .add(function(){roll(0)},at+n*.035+.1);
    });
    gsap.set(".bar-row .odo-s",{yPercent:0});
    ScrollTrigger.create({trigger:"#bars",start:"top 72%",once:true,onEnter:function(){tl.play()}});
  }

  /* ---------- what it cleans: items dealt from a pile into their bucket ---------- */
  function sorting(){
    var lists=$$(".lists .list"),never=lists[2];if(!never)return;
    never.classList.add("never");
    var h3i=never.querySelector("h3 .ico");h3i.insertAdjacentHTML("beforeend",'<span class="shield">'+IC.shield+'</span>');
    $$("li .ico",never).forEach(function(i,k){i.style.setProperty("--k",k);i.insertAdjacentHTML("beforeend",'<span class="lk">'+IC.lock+'</span>')});
    function lock(on){never.classList.toggle("locked",on)}
    mm.add("(min-width:981px)",function(){
      var cols=lists.map(function(l){return $$("li",l)}),order=[];
      for(var k=0;k<6;k++)cols.forEach(function(c){if(c[k])order.push(c[k])});
      var grid=$(".lists"),jit=order.map(function(){return [R(-40,40),R(-20,20),R(-9,9)]});
      function off(i,axis){var g=grid.getBoundingClientRect(),r=order[i].getBoundingClientRect();
        return axis==="x"?(g.left+g.width/2-(r.left+r.width/2))*.92+jit[i][0]:(g.top+140-(r.top+r.height/2))*.92+jit[i][1]-i*2}
      grid.classList.add("sorting");
      var tl=gsap.timeline({scrollTrigger:{trigger:grid,start:"top 82%",end:"top 22%",scrub:.9,invalidateOnRefresh:true,
        onUpdate:function(s){lock(s.progress>.97)}}});
      order.forEach(function(li,i){
        tl.from(li,{x:function(){return off(i,"x")},y:function(){return off(i,"y")},rotation:jit[i][2]*1.4,scale:.6,
          boxShadow:"0 0 0 10px rgba(255,255,255,1),0 18px 30px -14px rgba(14,27,23,.38)",backgroundColor:"rgba(255,255,255,1)",
          duration:1,ease:"back.out(1.15)"},i*.16);
      });
      return function(){grid.classList.remove("sorting");lock(false)};
    });
    mm.add("(max-width:980px)",function(){
      lists.forEach(function(l){
        var ic=$$("li .ico",l);
        ScrollTrigger.create({trigger:l,start:"top 75%",once:true,onEnter:function(){
          gsap.fromTo(ic,{scale:0,rotation:-60},{scale:1,rotation:0,duration:.7,ease:"back.out(2.4)",stagger:.07,onComplete:function(){if(l===never)lock(true)}});
        }});
      });
    });
  }

  /* ---------- six steps ---------- */
  function steps(){
    var how=$(".how"),ol=$(".timeline"),lis=$$("li",ol);
    mm.add("(min-width:981px) and (min-height:640px)",function(){
      how.classList.add("pin");
      var stage=el("div","stage"),num=el("div","stage-num"),strip=el("div","stage-strip"),body=el("div","stage-body"),ticks=el("div","stage-ticks");
      num.setAttribute("aria-hidden","true");ticks.setAttribute("aria-hidden","true");
      lis.forEach(function(_,i){strip.appendChild(el("span",null,"0"+(i+1)));ticks.appendChild(el("i"))});
      num.appendChild(strip);ol.parentNode.insertBefore(stage,ol);body.appendChild(ol);stage.appendChild(ticks);stage.appendChild(num);stage.appendChild(body);
      var tk=$$("i",ticks);
      function size(){var m=0;lis.forEach(function(li){m=Math.max(m,li.offsetHeight)});body.style.height=m+"px"}
      size();ScrollTrigger.addEventListener("refreshInit",size);
      var H=function(){return body.offsetHeight+30};
      gsap.set(lis.slice(1),{y:H});gsap.set(tk.slice(1),{scaleX:.32});
      var n=lis.length,tl=gsap.timeline({defaults:{ease:"power3.inOut",duration:1}});
      for(var k=0;k<n-1;k++){
        var a=lis[k],b=lis[k+1];
        tl.to(a,{y:function(){return -H()},rotation:-2},k)
          .fromTo(b,{y:H,rotation:3},{y:0,rotation:0,immediateRender:false},k)
          .fromTo(b.querySelector("p"),{y:46},{y:0,ease:"power3.out"},k+.1)
          .to(strip,{yPercent:-(k+1)*100/n},k)
          .to(tk[k],{scaleX:.32,backgroundColor:"#DCE5E1"},k)
          .to(tk[k+1],{scaleX:1,backgroundColor:"#12B886",ease:"back.out(2)"},k);
      }
      var st=ScrollTrigger.create({trigger:how,pin:true,invalidateOnRefresh:true,start:"center 54%",end:function(){return "+="+Math.round(innerHeight*.62*(n-1))},
        scrub:.7,animation:tl,snap:{snapTo:1/(n-1),duration:{min:.25,max:.6},delay:.08,ease:"power2.inOut"}});
      return function(){ScrollTrigger.removeEventListener("refreshInit",size);st.kill();tl.kill();ol.parentNode===body&&stage.parentNode.insertBefore(ol,stage);stage.remove();how.classList.remove("pin");gsap.set(lis,{clearProps:"all"});$$("p",ol).forEach(function(p){gsap.set(p,{clearProps:"all"})})};
    });
    mm.add("(max-width:980px),(max-height:639px)",function(){
      var st=ScrollTrigger.create({trigger:ol,start:"top 62%",end:"bottom 62%",scrub:true,onUpdate:function(s){
        ol.style.setProperty("--p",s.progress.toFixed(3));
        var mid=innerHeight*.62;lis.forEach(function(li){li.classList.toggle("on",li.getBoundingClientRect().top+22<=mid)});
      }});
      ol.classList.add("fill");
      return function(){st.kill();ol.classList.remove("fill")};
    });
  }

  /* ---------- changelog: a release timeline you drag ---------- */
  function changelog(){
    var list=$(".rels"),cards=$$(".rel",list),n=cards.length;if(!n)return;
    var clip=el("div","rels-clip");list.parentNode.insertBefore(clip,list);clip.appendChild(list);
    var sc=el("div","scrub");
    sc.innerHTML='<div class="scrub-ends" aria-hidden="true"><span>Newer</span><span>Older</span></div><div class="scrub-rail"><i class="scrub-fill"></i></div>';
    var rail=sc.querySelector(".scrub-rail"),fill=sc.querySelector(".scrub-fill"),nodes=[];
    cards.forEach(function(c,i){
      var v=c.querySelector(".rel-v").textContent,d=c.querySelector("time").textContent.replace(/, \d{4}$/,"");
      var b=el("button","scrub-node",'<i></i><span>'+v+'</span><small>'+d+'</small>');b.type="button";b.setAttribute("aria-label","Show "+v+", "+c.querySelector("time").textContent);
      b.style.left=(i/(n-1)*100)+"%";rail.appendChild(b);nodes.push(b);
      b.addEventListener("click",function(){go(i)});
    });
    var knob=el("span","scrub-knob");knob.tabIndex=0;knob.setAttribute("role","slider");knob.setAttribute("aria-label","Release");knob.setAttribute("aria-valuemin","1");knob.setAttribute("aria-valuemax",String(n));
    rail.appendChild(knob);clip.parentNode.insertBefore(sc,clip);
    list.classList.add("rtrack");
    var S={p:0},W=380,G=18,cur=-1;
    function measure(){var cw=clip.clientWidth;W=cw>=900?Math.min(420,Math.round(cw*.38)):cw-44;G=cw>=900?22:14;cards.forEach(function(c){c.style.width=W+"px"});render()}
    function render(){
      var p=S.p,rw=rail.clientWidth;
      gsap.set(list,{x:-p*(W+G)});
      gsap.set(knob,{x:Math.max(0,Math.min(1,p/(n-1)))*rw});
      gsap.set(fill,{scaleX:Math.max(0,Math.min(1,p/(n-1)))});
      cards.forEach(function(c,i){var d=Math.min(1,Math.abs(i-p));gsap.set(c,{scale:1-d*.05,opacity:1-d*.42})});
      var i=Math.max(0,Math.min(n-1,Math.round(p)));
      if(i!==cur){cur=i;cards.forEach(function(c,k){c.classList.toggle("cur",k===i)});nodes.forEach(function(b,k){b.classList.toggle("on",k<=i);b.classList.toggle("at",k===i)});
        knob.setAttribute("aria-valuenow",String(i+1));knob.setAttribute("aria-valuetext",cards[i].querySelector(".rel-v").textContent+", "+cards[i].querySelector("time").textContent)}
    }
    function go(i,v){i=Math.max(0,Math.min(n-1,i));gsap.to(S,{p:i,duration:v?.9:1,ease:"elastic.out(1,.78)",onUpdate:render,overwrite:true})}
    function drag(target,fromRail){
      var x0,p0,lx,lt,vx=0,moved=false,id=null;
      target.addEventListener("pointerdown",function(e){
        if(e.button!==0)return;if(!fromRail&&e.target.closest("a"))moved=false;
        id=e.pointerId;x0=lx=e.clientX;lt=performance.now();vx=0;moved=false;gsap.killTweensOf(S);
        if(fromRail&&!e.target.closest(".scrub-node")){var r=rail.getBoundingClientRect();S.p=Math.max(0,Math.min(1,(e.clientX-r.left)/r.width))*(n-1);render()}
        p0=S.p;target.setPointerCapture&&target.setPointerCapture(id);list.classList.add("dragging");
      });
      target.addEventListener("pointermove",function(e){
        if(e.pointerId!==id)return;var dx=e.clientX-x0;if(Math.abs(dx)>4)moved=true;
        var t=performance.now();vx=(e.clientX-lx)/Math.max(1,t-lt);lx=e.clientX;lt=t;
        var p=fromRail?p0+dx/rail.clientWidth*(n-1):p0-dx/(W+G);
        if(p<0)p=p/3;if(p>n-1)p=n-1+(p-n+1)/3;S.p=p;render();
      });
      function up(e){if(e.pointerId!==id)return;id=null;list.classList.remove("dragging");
        var fling=fromRail?vx*120/rail.clientWidth*(n-1):-vx*120/(W+G);go(Math.round(S.p+Math.max(-1,Math.min(1,fling))),true)}
      target.addEventListener("pointerup",up);target.addEventListener("pointercancel",up);
      if(!fromRail)target.addEventListener("click",function(e){if(moved){e.preventDefault();e.stopPropagation();moved=false}},true);
    }
    drag(clip,false);drag(rail,true);
    knob.addEventListener("keydown",function(e){var k=e.key,i=Math.round(S.p);
      if(k==="ArrowRight"||k==="ArrowDown")go(i+1);else if(k==="ArrowLeft"||k==="ArrowUp")go(i-1);else if(k==="Home")go(0);else if(k==="End")go(n-1);else return;e.preventDefault()});
    cards.forEach(function(c,i){c.addEventListener("focusin",function(){clip.scrollLeft=0;go(i)});
      c.addEventListener("click",function(e){if(i!==cur&&!e.target.closest("a")){go(i)}})});
    measure();window.addEventListener("resize",measure);
    /* First time it comes up: the knob slides in from the oldest release to the latest. */
    ScrollTrigger.create({trigger:sc,start:"top 80%",once:true,onEnter:function(){S.p=1.6;render();go(0)}});
  }

  /* ---------- in-page links (native smooth scroll fights the pinned section) ---------- */
  function anchors(){
    document.addEventListener("click",function(e){
      var a=e.target.closest&&e.target.closest('a[href^="#"]');if(!a)return;var t=a.getAttribute("href");if(t.length<2)return;var d=document.getElementById(t.slice(1));if(!d)return;
      e.preventDefault();var y=d.getBoundingClientRect().top+scrollY-(t==="#main"?0:70),o={y:scrollY};
      gsap.to(o,{y:y,duration:Math.min(1.4,.5+Math.abs(y-scrollY)/4000),ease:"power3.inOut",onUpdate:function(){scrollTo(0,o.y)},onComplete:function(){history.replaceState(null,"",t);if(t==="#main")return;d.setAttribute("tabindex","-1");d.focus({preventScroll:true})}});
    });
  }

  var fontsReady=document.fonts&&document.fonts.ready?Promise.race([document.fonts.ready,new Promise(function(r){setTimeout(r,1200)})]):Promise.resolve();
  fontsReady.then(start);
})();
