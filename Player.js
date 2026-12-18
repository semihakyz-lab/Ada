// JavaScript for Automation, invoked only while the pointer is over Ada.
function optional(fn, fallback) { try { return fn() || fallback } catch (_) { return fallback } }
function step(pos, duration, command) {
    return Math.max(0, Math.min(duration || Infinity,pos+(command==='next'?10:-10)))
}
// This function is self-contained. Never interpolate titles or website data into code.
function webVideo(command) {
    var videos=Array.from(document.querySelectorAll('video,audio')).filter(function(v){return v.currentSrc || v.srcObject || v.readyState})
    var v=videos.find(function(x){return !x.paused && !x.ended}) || videos[0]
    if(!v)return ''
    if(command==='toggle'){if(v.paused)v.play();else v.pause()}
    if((command==='next'||command==='previous') && Number.isFinite(v.duration))
        v.currentTime=Math.max(0,Math.min(v.duration,v.currentTime+(command==='next'?10:-10)))
    var cover=''
    try {
        var c=document.createElement('canvas');c.width=128;c.height=96
        var image=v.videoWidth?v:Array.from(document.images).find(function(i){return i.complete && i.naturalWidth && (i.currentSrc===v.poster || i.currentSrc===(document.querySelector('meta[property="og:image"]')||{}).content || i.currentSrc===(document.querySelector('link[rel~="icon"]')||{}).href)})
        if(image){c.getContext('2d').drawImage(image,0,0,128,96);cover=c.toDataURL('image/jpeg',.74)}
    } catch(e){}
    return JSON.stringify({cover:cover,playing:!v.paused,title:document.title.slice(0,160),position:v.currentTime,duration:Number.isFinite(v.duration)?v.duration:0})
}
function browser(app,id,command) {
    if(!app.windows.length)return null
    var safari=id==='com.apple.Safari', win=app.windows[0], tab=safari?win.currentTab():win.activeTab()
    var link=optional(function(){return tab.url()},'')
    if(!/^https?:\/\//i.test(link))return null
    var youtube=/^https?:\/\/([a-z0-9-]+\.)*youtube\.com\/(watch\?|shorts\/|live\/|embed\/)/i.test(link)
    var known=youtube || /^https?:\/\/([a-z0-9-]+\.)*(vimeo\.com\/\d+|netflix\.com\/watch\/|twitch\.tv\/\w|dailymotion\.com\/video\/)/i.test(link)
    var script='('+webVideo.toString()+')('+JSON.stringify(command)+')'
    var result=optional(function(){return safari?app.doJavaScript(script,{in:tab}):tab.execute({javascript:script})},'')
    var title=youtube?'YouTube':(safari?'Safari':'Chrome')
    if(!result)return known?{system:true,source:title,title:optional(function(){return safari?tab.name():tab.title()},title)}:null
    var data=JSON.parse(result)
    return {cover:String(data.cover||"").slice(0,40000),source:title,title:String(data.title||title).slice(0,160),playing:data.playing===true,seek:true,position:Number(data.position)||0,duration:Number(data.duration)||0}
}
function inspect(id,cmd) {
    var app=Application(id)
    if(!app.running())return null
    if(id==='com.apple.Safari'||id==='com.google.Chrome')return browser(app,id,cmd)
    if(id==='com.apple.Music'||id==='com.spotify.client'){
        var music=id==='com.apple.Music'
        if(cmd==='toggle')app.playpause()
        if(cmd==='next')app.nextTrack()
        if(cmd==='previous')app.previousTrack()
        var track=app.currentTrack
        return {source:music?'Müzik':'Spotify',playing:app.playerState()==='playing',
          title:optional(function(){return track.name()},'Oynatmaya hazır'),
          artist:optional(function(){return track.artist()},''),
          duration:optional(function(){return track.duration()},0)/(music?1:1000),
          position:optional(function(){return app.playerPosition()},0)}
    }
    if(id==='com.apple.QuickTimePlayerX'){
        if(!app.documents.length)return null
        var doc=app.documents[0]
        if(cmd==='toggle'){if(doc.playing())doc.pause();else doc.play()}
        if(cmd==='previous'||cmd==='next')doc.currentTime=step(doc.currentTime(),doc.duration(),cmd)
        return {source:'QuickTime',title:doc.name(),playing:doc.playing(),seek:true,position:doc.currentTime(),duration:doc.duration()}
    }
    if(id==='org.videolan.vlc'){
        if(cmd==='toggle')app.play()
        if(cmd==='previous'||cmd==='next')app.currentTime=step(app.currentTime(),app.duration(),cmd)
        return {source:'VLC',title:optional(function(){return app.nameOfCurrentItem()},'Video'),playing:app.playing(),seek:true,position:app.currentTime(),duration:app.duration()}
    }
}
function run(args){
    var cmd=args.shift(),rows=[]
    if(['status','toggle','previous','next'].indexOf(cmd)<0)return '[]'
    args.forEach(function(id){
        try{
            var row=inspect(id,cmd)
            if(row){row.id=id;rows.push(row)}
        } catch(e) {rows.push({id:id,error:true})}
    })
    return JSON.stringify(rows)
}
