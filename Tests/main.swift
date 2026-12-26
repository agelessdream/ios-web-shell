import Foundation

/// 在桌面 Swift 上执行与应用相同的导航、状态机和恢复逻辑。
var checks = 0
func check(_ pass: Bool, _ line: Int = #line) {
    precondition(pass, "failed at \(line)")
    checks += 1
}
func link(_ text: String) -> URL { URL(string:text)! }
check(Site.bridge(Site.home))
check(Site.bridge(Site.family))
check(Site.familyPage(Site.family) && !Site.groupPage(Site.family))
check(Site.groupPage(Site.home) && !Site.familyPage(Site.home))
for suffix in ["/web","/web/","/web/mine/bindings/scan","/web?x=1"] {
    check(Site.familyPage(link("https://portal.example.invalid"+suffix)))
}
for suffix in ["/desk","/desk/","/desk/tasks","/desk?x=1"] {
    check(Site.groupPage(link("https://portal.example.invalid"+suffix)))
}
for bad in ["https://mail.example.invalid/web","https://mail.example.invalid/desk/","https://portal.example.invalid/","https://portal.example.invalid/desk-api/x","https://portal.example.invalid/web-other","http://portal.example.invalid/web"] {
    check(!Site.groupPage(link(bad)) && !Site.familyPage(link(bad)))
}
check(Site.allowed(Site.mail) && !Site.bridge(Site.mail))
let inlineMail = link("about:srcdoc")
for host in ["mail.example.invalid","inbox.example.invalid"] {
    let inbox = link("https://" + host + "/inbox")
    check(Site.mailBodyFrame(inlineMail, page:inbox, mainFrame:false))
    check(!Site.mailBodyFrame(inlineMail, page:inbox, mainFrame:true))
    check(!Site.mailBodyFrame(inlineMail, page:inbox, mainFrame:nil))
    check(!Site.mailBodyFrame(link("about:srcdoc?url=x"), page:inbox, mainFrame:false))
    check(!Site.bridge(inbox))
}
for invalid in ["https://portal.example.invalid/inbox","https://mail.example.invalid/login","http://mail.example.invalid/inbox","https://mail.example.invalid.invalid/inbox","https://mail.example.invalid:8443/inbox","https://x@mail.example.invalid/inbox"] {
    check(!Site.mailBodyFrame(inlineMail, page:link(invalid), mainFrame:false))
}
check(!Site.mailBodyFrame(inlineMail, page:nil, mainFrame:false))
check(!Site.allowed(inlineMail) && !Site.bridge(inlineMail))
for bad in ["https://portal.example.invalid.example.com/web/","http://portal.example.invalid/web/","https://a@portal.example.invalid/web/","https://portal.example.invalid:9999/web/","https://portal.example.invalid/desk-api/users","file:///private","javascript:void(0)"] {
    check(!Site.bridge(link(bad)))
}
// 非相邻打开者、关闭后台和中间层，以及冷启动恢复。
let artistURL = "https://portal.example.invalid/desk/metrics/projects/12"
let trendURL = artistURL + "?source=SECONDARY&metric=COLLECT&at=2026-12-25T00:00:00"
check(Site.bookmark(link(trendURL+"&unrelated=1#ignored"),fixed:true).absoluteString == trendURL)
check(Site.bookmark(link(artistURL+"?source=other&at=abc&metric=bad"),fixed:true).absoluteString == artistURL)
check(Site.bookmark(link(artistURL+"?metric=VIEW&metric=LIKE"),fixed:true).absoluteString == artistURL)
let desk = "https://portal.example.invalid/desk/work-list"
check(Site.bookmark(link(desk+"?taskId=42&private=drop#ignored"),fixed:true).absoluteString == desk+"?taskId=42")
for bad in ["0","-1","%2F","002","1&taskId=2","9007199254740992"] {
    check(Site.bookmark(link(desk+"?taskId="+bad),fixed:true).absoluteString == desk)
}
var tree = Tabs()
check(tree.append(Site.family))
check(tree.append(Site.mail))
tree.selected = 1
check(tree.append(Site.family))
tree = Tabs.restore(try JSONEncoder().encode(tree))
check(tree.close(3) && tree.selected == 1)
check(tree.append(Site.family) && tree.close(1) && tree.selected == 2)
check(tree.close(2) && tree.selected == 0)
for path in ["/desk/work-list","/desk/mail/mailboxes","/desk/mail/messages","/desk/metrics/projects/42","/desk/metrics/entries/15"] {
    let url = link("https://portal.example.invalid"+path+"?secret=ignored#ignored")
    check(Site.bookmark(url,fixed:true).absoluteString == "https://portal.example.invalid"+path)
}
check(Site.bookmark(link("https://portal.example.invalid/desk/metrics/projects/0/pay"),fixed:true) == Site.home)
var tabs = Tabs()
check(tabs.selected == 0 && tabs.items.count == 1)
check(!tabs.close(0))
for _ in 1...7 { check(tabs.append(Site.family)) }
check(!tabs.append(Site.mail))
let last = tabs.items.last!.id
check(tabs.close(2) && tabs.items[tabs.selected].id == last)
check(tabs.close(tabs.selected) && tabs.selected == 5)
tabs.items[0].url = Site.mail
tabs.items[1].url = link("https://portal.example.invalid/web/handoff?accountId=1")
tabs.items[2].url = link("https://portal.example.invalid/web/mine/orders?private=1")
tabs.items[3].url = link("https://portal.example.invalid/web/mine/orders/pay")
let clean = Tabs.restore(try JSONEncoder().encode(tabs))
check(clean.items[0].url == Site.home)
check(clean.items[1].url == Site.family)
check(clean.items[2].url.query == nil)
check(clean.items[3].url == Site.family)
check(clean.selected == 5)
tabs.selected = -1
check(Tabs.restore(try JSONEncoder().encode(tabs)).items.count == 1)
check(Tabs.restore(Data()).items.count == 1)
let ali = "alipays://platformapi/startapp?appId=20000125&orderSuffix=fixture"
// 使用合成路径测试格式，不嵌入任何应用标识。
let sampleApp = "wx" + String(repeating:"T",count:16)
let wx = "weixin://app/\(sampleApp)/pay/?nonceStr=a&package=Sign%3DWXPay&partnerId=1&prepayId=b&timeStamp=1700000000&sign=sample&signType=SHA1"
check(Site.payment(link(ali)))
check(Site.payment(link(wx)))
for bad in [ali+"&redirect=https://example.org",wx+"&sign=b",ali+"#x",ali.replacingOccurrences(of:"20000125",with:"1"),wx.replacingOccurrences(of:"/pay/",with:"/foo/"),"shell://success"] {
    check(!Site.payment(link(bad)))
}
var flight = Handoff()
let a = Origin(tab:UUID(),doc:"a",id:"1"), b = Origin(tab:UUID(),doc:"b",id:"2")
check(flight.begin(a))
check(!flight.begin(a) && !flight.begin(b))
check(flight.resume() == nil)
flight.leave()
check(flight.resume() == a)
check(flight.resume() == nil)
check(flight.begin(b))
flight.cancel(a)
check(flight.origin == b)
flight.cancel(b)
check(flight.origin == nil)
// 同一标签、同一文档上的重新发起有独立编号，旧取消或重复前台信号不得消费新请求。
let retryOrigin = Origin(tab:a.tab,doc:a.doc,id:"retry")
check(flight.begin(a))
flight.leave()
flight.cancel(a)
check(flight.resume() == nil)
check(flight.begin(retryOrigin))
flight.cancel(a)
check(!flight.begin(b))
check(flight.resume() == nil)
flight.leave()
flight.leave()
check(flight.resume() == retryOrigin)
check(flight.resume() == nil)
check(flight.begin(a))
flight.cancel(Origin(tab:a.tab,doc:"reloaded",id:a.id))
check(flight.origin == a)
flight.cancel(a)
check(flight.origin == nil)
for type in ["order","vip","artist"] {
    check(Site.exportPath(type,"12") != nil)
    for bad in ["0","-1","1/../../","12?other","12.5","12345678901234567890"] { check(Site.exportPath(type,bad) == nil) }
}
check(Site.exportPath("other","1") == nil)
for (address,ok) in [("https://updates.example.invalid/ios/WebShell.ipa",true),("https://example.org/ios/WebShell.ipa",false),("https://updates.example.invalid/ios/WebShell.apk",false),("https://updates.example.invalid/ios/WebShell.ipa?a=b",false)] {
    check(ReleaseInfo(version:"1.2.0",sha256:String(repeating:"a",count:64),url:link(address)).valid == ok)
}
let rawOrder = "method=alipay.trade.app.pay&biz_content=%7B%22x%22%3A1%7D&sign=abc%2B%2F%3D+xyz=="
var original = URLComponents(string:"alipays://platformapi/startapp")!
original.queryItems = [URLQueryItem(name:"appId",value:"20000125"),URLQueryItem(name:"orderSuffix",value:rawOrder)]
check(Site.alipayOrder(original.url!) == rawOrder)
check(Site.alipayOrder(link(ali)) == nil && Site.alipayOrder(link(wx)) == nil)
for bad in ["","sign=bad","method=alipay.trade.app.pay&sign=",rawOrder+"&sign=again",rawOrder+"\n",rawOrder+String(repeating:"a",count:32768),rawOrder.replacingOccurrences(of:".pay",with:".refund")] {
    check(!Site.validOrder(bad))
}
check(Site.isCallback(link("tabbedwebshellsamplepay://safepay/?example")))
for bad in ["tabbedwebshellsamplepay://safepay.example.org","https://safepay/","tabbedwebshellsamplepay://user@safepay/"] {
    check(!Site.isCallback(link(bad)))
}
let room = link("https://portal.example.invalid/web/rooms/chat/15?chatId=abc&meUserId=1")
check(BubbleDrafts.valid("1:15:abc",room))
for other in ["2:15:abc","1:16:abc","1:15:xyz","1:15:../"] { check(!BubbleDrafts.valid(other,room)) }
check(!BubbleDrafts.valid("1:15:abc",link(room.absoluteString+"&chatId=abc")))
check(!BubbleDrafts.valid("1:15:abc",Site.family))
let vault = BubbleDrafts(directory:FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
let tabA = UUID(), tabB = UUID(), time = Date()
vault.save(tabA,"1:15:a","未发送",now:time)
check(vault.read(tabA,"1:15:a",now:time) == "未发送")
check(vault.read(tabB,"1:15:a").isEmpty && vault.read(tabA,"2:15:a").isEmpty)
check(vault.read(tabA,"1:15:a",now:time.addingTimeInterval(86400)).isEmpty)
vault.save(tabA,"1:15:a","")
check(vault.read(tabA,"1:15:a").isEmpty)
vault.save(tabB,"1:15:a","草稿")
vault.prune([tabA])
check(vault.read(tabB,"1:15:a").isEmpty)
try? FileManager.default.removeItem(at:vault.directory)
// 只有原地址完全等于书签时保留位置，越界和敏感链接降级。
var scrollTabs = Tabs()
for (path,y,expected) in [("/desk/tasks",360,360),("/desk/tasks",-1,0),("/desk/tasks",1000001,0),("/desk/tasks?secret=test",200,0),("/web/payment",500,0)] {
    scrollTabs.items[0].url = link("https://portal.example.invalid"+path)
    scrollTabs.items[0].offset = y
    let encoded = try JSONEncoder().encode(scrollTabs)
    check((Tabs.restore(encoded).items[0].offset ?? 0) == expected)
}
print("Policy checks passed:", checks)
