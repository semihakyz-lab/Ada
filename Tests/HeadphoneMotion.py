from pathlib import Path
import os
from playwright.sync_api import sync_playwright

with sync_playwright() as runner:
    browser = runner.chromium.launch(executable_path=os.environ.get("CHROMIUM", "/usr/bin/chromium"))
    page = browser.new_page(viewport={"width": 960, "height": 540})
    page.set_content(Path("../Ada-Onizleme.html").read_text())
    page.evaluate("if(state.open)send('toggle')")
    page.wait_for_timeout(500)
    for shape in ["pill", "notch"]:
        result = page.evaluate("""shape => {
            stopArrival()
            stylePrefs.shape=shape
            renderStyle()
            const root=$('island')
            const center=()=>root.getBoundingClientRect().left+root.getBoundingClientRect().width/2
            const anchor=center()
            function sample(){
                const anim=root.getAnimations().find(a=>a.animationName==='join')
                anim.pause()
                return [0,.25,.5,.75,.999].map(t=>{
                    anim.currentTime=t*anim.effect.getTiming().duration
                    const clip=getComputedStyle(root).clipPath
                    const nums=clip.split(' round')[0].slice(6).split(" ").map(parseFloat)
                    const right=nums[1]??nums[0],left=nums[3]??right
                    return [center()-anchor+(left-right)/2,root.offsetWidth-left-right]
                })
            }
            showArrival()
            const opening=sample()
            dismissAudio()
            const closing=sample()
            stopArrival()
            return {opening,closing}
        }""",shape)
        for key in ("opening","closing"):
            frames=result[key]
            assert all(abs(offset)<0.01 for offset,width in frames),frames
            widths=[width for _,width in frames]
            assert widths==sorted(widths,reverse=key=="closing"),widths
            assert abs(min(widths)-198)<1 and abs(max(widths)-480)<1,widths
        print(shape, "centered opening and closing passed")
    # The native mask alone must define the silhouette throughout arrival.
    for shape in ["docked", "hardware"]:
        frames = page.evaluate("""shape => {
            document.body.classList.add('swiftSurface')
            const root=$('island')
            root.classList.remove('docked','hardware')
            root.classList.add(shape)
            function snapshot(){
                const s=getComputedStyle(root)
                return [s.borderRadius,s.clipPath,s.animationName,s.transform]
            }
            const idle=snapshot()
            showArrival()
            const arrival=snapshot()
            dismissAudio()
            const leaving=snapshot()
            stopArrival()
            return [idle,arrival,leaving]
        }""",shape)
        assert all(frame==["0px","none","none","none"] for frame in frames),frames
        print(shape, "single native contour passed")
    browser.close()
