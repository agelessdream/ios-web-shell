import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// 只用几何形状生成独立的标签页示例图标，不依赖外部资源。
let target = URL(fileURLWithPath:"App/Assets.xcassets/AppIcon.appiconset/AppIcon.png") as CFURL
guard let ctx = CGContext(data:nil,width:1024,height:1024,bitsPerComponent:8,bytesPerRow:4096,
                          space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue),
      let dest = CGImageDestinationCreateWithURL(target,UTType.png.identifier as CFString,1,nil) else {
    fatalError("Cannot initialize app icon")
}
ctx.setFillColor(red:0.09,green:0.18,blue:0.36,alpha:1)
ctx.fill(CGRect(x:0,y:0,width:1024,height:1024))
ctx.setStrokeColor(red:0.36,green:0.82,blue:0.90,alpha:1)
ctx.setLineWidth(58)
ctx.addPath(CGPath(roundedRect:CGRect(x:336,y:344,width:470,height:470),cornerWidth:90,cornerHeight:90,transform:nil))
ctx.strokePath()
ctx.setFillColor(red:0.96,green:0.98,blue:1,alpha:1)
ctx.addPath(CGPath(roundedRect:CGRect(x:188,y:190,width:530,height:530),cornerWidth:90,cornerHeight:90,transform:nil))
ctx.fillPath()
ctx.setFillColor(red:0.09,green:0.18,blue:0.36,alpha:1)
ctx.fill(CGRect(x:270,y:550,width:366,height:46))
guard let rgb = ctx.makeImage() else { fatalError("Cannot render app icon") }
CGImageDestinationAddImage(dest,rgb,nil)
guard CGImageDestinationFinalize(dest) else { fatalError("Cannot write app icon") }
