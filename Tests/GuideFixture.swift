import Foundation

@main enum GuideFixture {
    static func main() throws {
        let area=CGRect(x:0,y:0,width:963,height:480)
        let layouts=Mosaic.patterns(3).map { boxes in
            Mosaic.frames(boxes,in:area,gap:0).map{[$0.minX,area.maxY-$0.maxY,$0.width,$0.height]}
        }
        print(String(decoding:try JSONEncoder().encode(layouts),as:UTF8.self))
    }
}
