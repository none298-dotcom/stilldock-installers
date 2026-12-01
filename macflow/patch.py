import re
def sub(path, old, new):
    s = open(path).read()
    assert old in s, (path, old)
    open(path, 'w').write(s.replace(old, new, 1))
sub('Sources/AppDelegate.swift', '    func applicationDidFinishLaunching(_ notification: Notification) {\n', '    func applicationDidFinishLaunching(_ notification: Notification) {\n        FlowDriver.start()\n')
sub('Sources/StatsHooks.swift', '        if name == "button_tapped" { tapCount &+= 1 }\n', '        if name == "button_tapped" { tapCount &+= 1 }\n        L("STAT \\(name) \\(props.keys.sorted().joined(separator: ","))")\n')
sub('Sources/ProOffer.swift', '"&install=\\(InstallID.value)" + (offer', '"&install=\\(InstallID.value)" + (ProcessInfo.processInfo.environment["STILLDOCK_TEST_REFERRAL"].map { "&referral=" + $0 } ?? "") + (offer')
print("patched")
