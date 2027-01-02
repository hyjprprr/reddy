package reddy_engine.test

import reddy_engine.*
import reddy_engine.i18n.tr
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testBreakpointsAndPlans(): Unit {
    @Expect(breakpointOf(599.0), BP_COMPACT)
    @Expect(breakpointOf(600.0), BP_MEDIUM)
    @Expect(breakpointOf(839.0), BP_MEDIUM)
    @Expect(breakpointOf(840.0), BP_EXPANDED)
    @Expect(breakpointOf(0.0), BP_COMPACT)
    @Expect(breakpointLabel(BP_EXPANDED), tr("layout.three"))

    let phone = planFor(430.0, SCREEN_VALUE)
    @Expect(phone.columns, 1)
    @Expect(phone.showValue, true)
    @Expect(phone.showKeys, false)
    @Expect(phone.showConns, false)
    @Expect(phone.connsAsDrawer, false)
    let phoneConns = planFor(430.0, SCREEN_CONNS)
    @Expect(phoneConns.showConns, true)

    let tablet = planFor(700.0, SCREEN_KEYS)
    @Expect(tablet.columns, 2)
    @Expect(tablet.showKeys, true)
    @Expect(tablet.showValue, true)
    @Expect(tablet.showConns, false)
    @Expect(tablet.connsAsDrawer, true)
    @Expect(tablet.splittable, false)
    @Expect(tablet.railLabels, false)

    let pc = planFor(1280.0, SCREEN_CONNS)
    @Expect(pc.columns, 3)
    @Expect(pc.showConns, true)
    @Expect(pc.showKeys, true)
    @Expect(pc.showValue, true)
    @Expect(pc.splittable, true)
    @Expect(pc.railLabels, true)

    let phonePubsub = planFor(430.0, SCREEN_PUBSUB)
    @Expect(phonePubsub.columns, 1)
    @Expect(SCREEN_PUBSUB, "pubsub")
    @Expect(PUBSUB_SEG_CHANNEL, "channel")
    @Expect(PUBSUB_SEG_STREAM, "stream")

    @Expect(clampConnsWidth(100.0, 1280.0, 320.0), PANE_CONNS_MIN)
    @Expect(clampConnsWidth(500.0, 1280.0, 320.0), PANE_CONNS_MAX)
    @Expect(clampConnsWidth(500.0, 1000.0, 400.0), 280.0)
    @Expect(clampKeysWidth(100.0, 1280.0, 216.0), PANE_KEYS_MIN)
    @Expect(clampKeysWidth(900.0, 1280.0, 216.0), PANE_KEYS_MAX)
    @Expect(clampKeysWidth(900.0, 1000.0, 216.0), 464.0)
}

@Test
func testShellNavStack(): Unit {
    let nav = ShellNav()
    @Expect(nav.current(), SCREEN_CONNS)
    @Expect(nav.depth(), 1)
    nav.push(SCREEN_KEYS)
    @Expect(nav.current(), SCREEN_KEYS)
    @Expect(nav.depth(), 2)
    nav.push(SCREEN_VALUE)
    @Expect(nav.current(), SCREEN_VALUE)
    @Expect(nav.push(SCREEN_KEYS), SCREEN_KEYS)
    @Expect(nav.depth(), 2)
    @Expect(nav.contains(SCREEN_VALUE), false)
    @Expect(nav.pop(), SCREEN_CONNS)
    @Expect(nav.pop(), "")
}

@Test
func testShellNavSelectionAndConnection(): Unit {
    let single = ShellNav()
    single.push(SCREEN_KEYS)
    single.selectKey("user:1", true)
    @Expect(single.current(), SCREEN_VALUE)
    @Expect(single.selectedKey, "user:1")

    let wide = ShellNav()
    wide.push(SCREEN_KEYS)
    wide.selectKey("user:2", false)
    @Expect(wide.current(), SCREEN_KEYS)
    @Expect(wide.selectedKey, "user:2")
    wide.switchConnection("prod")
    @Expect(wide.current(), SCREEN_KEYS)
    @Expect(wide.selectedKey, "")
    @Expect(wide.connectionId, "prod")
    @Expect(wide.depth(), 2)

    let crumb = ShellNav()
    crumb.push(SCREEN_KEYS)
    crumb.selectKey("order:9", true)
    @Expect(crumb.describe("prod-cache"), "prod-cache › 键 › order:9")
    @Expect(ShellNav().describe(""), "未选择连接")
}

@Test
func testShellNavWorkbench(): Unit {
    let nav = ShellNav()
    @Expect(nav.openWorkbench(), SCREEN_PUBSUB)
    @Expect(nav.depth(), 2)
    @Expect(nav.openWorkbench(), SCREEN_PUBSUB)
    @Expect(nav.depth(), 2)
    @Expect(nav.describe("prod"), "prod › 订阅 / 发布")
    @Expect(nav.closeWorkbench(), SCREEN_CONNS)
    @Expect(nav.depth(), 1)
}
