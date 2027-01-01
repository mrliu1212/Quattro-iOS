import XCTest

final class QuattroUITests: XCTestCase {
    let app = XCUIApplication()
    private func openJournal() {
        let tab = app.tabBars.buttons["词迹"]
        XCTAssertTrue(tab.wait(for: \.isHittable, toEqual: true, timeout: 10))
        tab.tap()
        // The tab bar can appear before the launch transition has settled.
        if !tab.wait(for: \.isSelected, toEqual: true, timeout: 3) { tab.tap() }
        XCTAssertTrue(app.buttons["by-topic"].waitForExistence(timeout: 8))
    }

    private func showTopics() {
        let topics = app.buttons["by-topic"]
        XCTAssertTrue(topics.wait(for: \.isHittable, toEqual: true, timeout: 5))
        topics.tap()
        if !topics.wait(for: \.isSelected, toEqual: true, timeout: 3) { topics.tap() }
        XCTAssertTrue(topics.wait(for: \.isSelected, toEqual: true, timeout: 5))
    }

    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    private func openFreshChat() -> XCUIElement {
        let chat = app.tabBars.buttons["聊天"]
        let starter = app.buttons["starter-weather"]
        XCTAssertTrue(chat.wait(for: \.isHittable, toEqual: true, timeout: 25))
        chat.tap()
        if !starter.waitForExistence(timeout: 10), !chat.isSelected, chat.isHittable { chat.tap() }
        XCTAssertTrue(starter.wait(for: \.isHittable, toEqual: true, timeout: 15))
        return starter
    }

    func testChatSearchAndSelect() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-testChatAPI"]
        app.launch()
        let starter = app.buttons["starter-weather"]
        XCTAssertTrue(starter.wait(for:\.isHittable,toEqual:true,timeout:30))
        starter.tap()
        let send = app.buttons["send"]
        if !send.wait(for:\.isEnabled,toEqual:true,timeout:5) { starter.tap() }
        send.tap()
        let answer = app.descendants(matching:.any)["chat-answer-0"].firstMatch
        XCTAssertTrue(answer.wait(for:\.isHittable,toEqual:true,timeout:15))
        answer.tap(withNumberOfTaps:3,numberOfTouches:1)
        let copy = app.buttons["copy-selection"].firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout:6))
        let quote = app.buttons["quote-selection"].firstMatch
        capture("triple")
        quote.tap()
        capture("quoted")
        let banner = app.staticTexts["quoted-chat"].firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout:5))
        XCTAssertTrue(banner.label.contains("Qué tiempo hace hoy"))
        app.buttons["取消引用"].firstMatch.tap()
        app.buttons["chat-search"].firstMatch.tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout:10))
        field.tap()
        field.typeText("tiempo")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS[c] 'tiempo'")).firstMatch.waitForExistence(timeout:6))
    }

    func testSelection32() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-testChatAPI"]
        app.launch()
        let starter = app.buttons["starter-weather"]
        XCTAssertTrue(starter.wait(for:\.isHittable,toEqual:true,timeout:30))
        starter.tap()
        let send = app.buttons["send"]
        if !send.wait(for:\.isEnabled,toEqual:true,timeout:5) { starter.tap() }
        send.tap()
        let answer = app.descendants(matching:.any)["chat-answer-0"].firstMatch
        XCTAssertTrue(answer.wait(for:\.isHittable,toEqual:true,timeout:15))
        let word = answer.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:67,dy:10))
        word.press(forDuration:0.8)
        let close = app.buttons["clear-selection"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout:6))
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout:6))
        word.tap()
        let quote = app.buttons["quote-selection"].firstMatch
        XCTAssertTrue(quote.waitForExistence(timeout:8))
        quote.tap()
        XCTAssertTrue(app.staticTexts["quoted-chat"].waitForExistence(timeout:8))
        app.buttons["取消引用"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["quoted-chat"].waitForNonExistence(timeout:6))
        let usage = app.buttons["token-usage"].firstMatch
        XCTAssertTrue(usage.waitForExistence(timeout:6))
        usage.tap()
        XCTAssertTrue(app.staticTexts["问题与材料"].firstMatch.waitForExistence(timeout:8))
    }

    func testChat24() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults", "-testChatAPI"]
        app.launch()
        let starter = openFreshChat()
        XCTAssertTrue(app.buttons["study-language"].label.contains("Español"))
        capture("StartChat")
        starter.tap()
        let send = app.buttons["send"]
        if !send.wait(for: \.isEnabled, toEqual: true, timeout: 3), starter.isHittable { starter.tap() }
        XCTAssertTrue(send.wait(for: \.isEnabled, toEqual: true, timeout: 8))
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 4)
        XCTAssertTrue(send.wait(for: \.isHittable, toEqual: true, timeout: 6))
        send.tap()
        let answer = app.descendants(matching: .any)["chat-answer-0"].firstMatch
        if !answer.waitForExistence(timeout: 4), send.isEnabled, send.label == "发送" { send.tap() }
        XCTAssertTrue(answer.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["OpenRouter"].exists)
        XCTAssertFalse(app.buttons["lookup-selection"].exists)
        XCTAssertFalse(app.buttons["chat-save-0"].exists)
        XCTAssertFalse(app.buttons["chat-lookup-0"].exists)
        XCTAssertFalse(app.buttons["查整句"].exists)
        XCTAssertFalse(app.buttons["加入词迹"].exists)
        capture("ChatAnswer")
        // Hit the middle of “tiempo” even if the answer width changes on selection.
        let word = answer.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 67, dy: 10))
        XCTAssertTrue(answer.wait(for: \.isHittable, toEqual: true, timeout: 12))
        word.press(forDuration: 1.0)
        let speak = app.descendants(matching:.any).matching(NSPredicate(format:"label == %@", "朗读")).firstMatch
        XCTAssertTrue(speak.waitForExistence(timeout:12))
        capture("ChatSelection")
        XCTAssertFalse(app.buttons["save-selection"].exists)
        let search = app.buttons["lookup-selection"]
        XCTAssertTrue(app.buttons["quote-selection"].exists)
        app.buttons["clear-selection"].tap()
        XCTAssertTrue(search.waitForNonExistence(timeout:5))
        word.tap()
        XCTAssertTrue(search.wait(for:\.isHittable,toEqual:true,timeout:10))
        search.tap()
        let close = app.buttons["return-chat"]
        XCTAssertTrue(app.buttons["ask-word"].waitForExistence(timeout: 12))
        XCTAssertTrue(close.wait(for: \.isHittable, toEqual: true, timeout: 5))
        close.tap()
        if !close.waitForNonExistence(timeout: 3), close.isHittable { close.tap() }
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        capture("BackToChat")
        XCTAssertTrue(answer.wait(for: \.isHittable, toEqual: true, timeout: 12))
        word.press(forDuration: 1.0)
        let whole = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "查整句")).firstMatch
        XCTAssertTrue(whole.wait(for: \.isHittable, toEqual: true, timeout: 12))
        whole.tap()
        XCTAssertTrue(close.waitForExistence(timeout: 12))
        XCTAssertTrue((app.textViews["word-headword"].value as? String ?? "").contains("¿Qué tiempo hace hoy?"))
        XCTAssertTrue(app.buttons["加入词迹"].wait(for: \.isHittable, toEqual: true, timeout: 6))
        app.buttons["加入词迹"].tap()
        XCTAssertTrue(app.buttons["save-topics"].waitForExistence(timeout: 12))
        let save = app.buttons["save-topics"]
        XCTAssertTrue(save.wait(for: \.isHittable, toEqual: true, timeout: 8))
        save.tap()
        if !save.waitForNonExistence(timeout: 4), save.isHittable { save.tap() }
        XCTAssertTrue(app.buttons["编辑收藏"].waitForExistence(timeout: 12))
        XCTAssertTrue(app.staticTexts["chat-saved-note"].label.contains("天气"))
        XCTAssertTrue((app.textViews["word-headword"].value as? String ?? "").contains("¿Qué tiempo hace hoy?"))
        capture("ChatSaved")
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        tab("聊天")
        XCTAssertTrue(answer.waitForExistence(timeout: 12))
        XCTAssertTrue(app.staticTexts["OpenRouter"].exists)
    }

    func testCollapseEnglish() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults", "-testChatAPI", "-testModels"]
        app.launch()
        let starter = openFreshChat()
        starter.tap()
        let send = app.buttons["send"]
        if !send.wait(for: \.isEnabled, toEqual: true, timeout: 4) { starter.tap() }
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 4)
        send.tap()
        let collapse = app.buttons["collapse-1"].firstMatch
        if !collapse.waitForExistence(timeout: 4), send.isEnabled, send.label == "发送" { send.tap() }
        XCTAssertTrue(collapse.waitForExistence(timeout: 7))
        tab("设置")
        app.buttons["interface-language"].tap()
        app.buttons["English"].tap()
        tab("Chat")
        XCTAssertTrue(collapse.wait(for: \.isHittable, toEqual: true, timeout: 7))
        XCTAssertTrue(collapse.label.contains("Collapse"))
        XCTAssertGreaterThan(collapse.frame.width, 72)
        capture("EnglishCollapse")
        collapse.tap()
        let folded = app.buttons["collapsed-1"].firstMatch
        if !folded.waitForExistence(timeout: 3), collapse.isHittable { collapse.tap() }
        XCTAssertTrue(folded.waitForExistence(timeout: 5))
        XCTAssertTrue(folded.label.contains("Expand"))
        folded.tap()
        XCTAssertTrue(collapse.waitForExistence(timeout: 6))
    }

    private func tab(_ name: String) {
        let control = app.tabBars.buttons[name]
        XCTAssertTrue(control.wait(for: \.isHittable, toEqual: true, timeout: 15))
        control.tap()
        for _ in 0..<3 {
            if control.wait(for: \.isSelected, toEqual:true, timeout:5) { return }
            control.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.45)).tap()
        }
        XCTAssertTrue(control.wait(for: \.isSelected,toEqual:true,timeout:6))
    }

    private func openModels(_ name: String = "choose-model") {
        let button = app.buttons[name].firstMatch
        if name == "default-model" {
            for _ in 0..<4 where !button.isHittable { app.swipeUp() }
        }
        XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 8))
        button.tap()
        let auto = app.buttons["model-auto"]
        if !auto.waitForExistence(timeout: 3), button.isHittable { button.tap() }
        XCTAssertTrue(auto.wait(for: \.isHittable, toEqual: true, timeout: 8))
    }

    private func pick(_ id: String) {
        let option = app.buttons["model-" + id]
        if !option.isHittable { app.swipeUp() }
        XCTAssertTrue(option.wait(for: \.isHittable, toEqual: true, timeout: 6))
        option.tap()
        if !option.waitForNonExistence(timeout: 3), option.isHittable { option.tap() }
        XCTAssertTrue(option.waitForNonExistence(timeout: 5))
    }

    func testTemplateSave() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-testChatAPI"]
        app.launch()
        let settings = app.buttons["聊天模板"].firstMatch
        XCTAssertTrue(settings.wait(for:\.isHittable,toEqual:true,timeout:25))
        settings.tap()
        let save = app.buttons["save-template"].firstMatch
        for _ in 0..<5 where !save.isHittable { app.swipeUp() }
        XCTAssertTrue(save.wait(for:\.isHittable,toEqual:true,timeout:10))
        XCTAssertTrue(save.isEnabled)
        save.tap()
        XCTAssertTrue(app.buttons["新模板"].firstMatch.waitForExistence(timeout:10))
        app.terminate()
        app.launchArguments = ["-uiTesting","-testChatAPI"]
        app.launch()
        XCTAssertTrue(settings.wait(for:\.isHittable,toEqual:true,timeout:25))
        settings.tap()
        for _ in 0..<5 where !save.isHittable { app.swipeUp() }
        XCTAssertTrue(app.buttons["新模板"].firstMatch.waitForExistence(timeout:10))
    }

    func testStudyVisibility() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-testChatAPI"]
        app.launch()
        tab("设置")
        let spanish = app.buttons["visible-es"].firstMatch
        XCTAssertTrue(spanish.waitForExistence(timeout:12))
        if !spanish.isHittable { app.swipeUp() }
        spanish.tap()
        XCTAssertTrue(app.buttons["rank-es"].waitForNonExistence(timeout:6))
        tab("聊天")
        let study = app.buttons["study-language"].firstMatch
        XCTAssertTrue(study.wait(for:\.isHittable,toEqual:true,timeout:10))
        XCTAssertFalse(study.label.contains("Español"))
        study.tap()
        XCTAssertTrue(app.buttons["English"].waitForExistence(timeout:10))
        XCTAssertFalse(app.buttons["Español"].exists)
    }

    func testPreferences28() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-testChatAPI"]
        app.launch()
        tab("设置")
        let italian = app.buttons["visible-it"].firstMatch
        XCTAssertTrue(italian.waitForExistence(timeout:12))
        italian.tap()
        XCTAssertTrue(app.buttons["rank-it"].waitForNonExistence(timeout:5))
        italian.tap()
        let rank = app.buttons["rank-it"]
        XCTAssertTrue(rank.waitForExistence(timeout:5))
        rank.tap()
        app.buttons["1"].firstMatch.tap()
        XCTAssertTrue(rank.wait(for:\.label,toEqual:"1",timeout:6))
        capture("LanguageRanking")
        tab("查词")
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        tab("查词")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout:6))
        app.swipeDown()
        _ = app.keyboards.firstMatch.waitForNonExistence(timeout:3)
        app.swipeDown()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout:8))
    }

    func testChat27() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-testChatAPI","-testModels"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["聊天"].wait(for: \.isSelected, toEqual: true, timeout: 20))
        let archive = app.buttons["chat-archive"]
        XCTAssertTrue(archive.wait(for: \.isHittable, toEqual: true, timeout: 8))
        archive.tap()
        let topics = app.buttons["主题"].firstMatch
        if !topics.waitForExistence(timeout: 8), archive.isHittable { archive.tap() }
        XCTAssertTrue(topics.waitForExistence(timeout: 10))
        topics.tap()
        XCTAssertTrue(topics.isSelected)
        app.buttons["完成"].firstMatch.tap()
        tab("查词")
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        tab("查词")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 6))
    }

    func testModels25() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults", "-testChatAPI", "-testModels"]
        app.launch()
        tab("聊天")
        let current = app.buttons["choose-model"]
        XCTAssertTrue(current.waitForExistence(timeout: 7))
        XCTAssertTrue(current.label.contains("Auto"))
        let route = app.staticTexts["next-destination"]
        XCTAssertTrue(route.label.contains("120B"))
        openModels()
        XCTAssertTrue(app.buttons["model-auto"].isSelected)
        XCTAssertTrue(app.buttons["model-oss120"].label.contains("tokens"))
        capture("ModelPicker")
        pick("qwen")
        XCTAssertTrue(current.label.contains("Qwen"))
        let starter = app.buttons["starter-weather"]
        XCTAssertTrue(starter.wait(for: \.isHittable, toEqual: true, timeout: 6))
        starter.tap()
        let send = app.buttons["send"]
        if !send.wait(for: \.isEnabled, toEqual: true, timeout: 3) { starter.tap() }
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 4)
        send.tap()
        let origin = app.staticTexts["answer-model-1"]
        if !origin.waitForExistence(timeout: 4), send.isEnabled, send.label == "发送" { send.tap() }
        XCTAssertTrue(origin.waitForExistence(timeout: 6))
        XCTAssertTrue(origin.label.contains("Qwen"))
        XCTAssertTrue(current.label.contains("Qwen"))
        XCTAssertTrue(route.label.contains("Qwen"))
        capture("ModelReply")
        openModels()
        XCTAssertTrue(app.buttons["model-qwen"].label.contains("97"))
        capture("DailyUsage")
        pick("device")
        XCTAssertTrue(route.label.contains("仅在本机"))
        app.terminate()
        app.launchArguments = ["-uiTesting", "-testChatAPI", "-testModels"]
        app.launch()
        tab("设置")
        openModels("default-model")
        XCTAssertTrue(app.buttons["model-qwen"].label.contains("97"))
        pick("oss20")
        tab("聊天")
        XCTAssertTrue(current.waitForExistence(timeout: 7))
        XCTAssertTrue(current.label.contains("20B") && !current.label.contains("120B"))
        XCTAssertTrue(origin.label.contains("Qwen"))
        app.terminate()
        app.launch()
        tab("聊天")
        XCTAssertTrue(current.waitForExistence(timeout: 7))
        XCTAssertTrue(current.label.contains("20B") && !current.label.contains("120B"))
    }

    func testAPISettings24() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launch()
        tab("聊天")
        openModels()
        let router = app.buttons["model-router"]
        XCTAssertTrue(router.wait(for: \.isHittable, toEqual: true, timeout: 6))
        router.tap()
        let key = app.secureTextFields.firstMatch
        XCTAssertTrue(key.waitForExistence(timeout: 7))
        capture("ConfigureAPI")
        key.tap()
        key.typeText("sk-or-simulator-test-value")
        let save = app.buttons["save-provider-key"]
        XCTAssertTrue(save.wait(for: \.isEnabled, toEqual: true, timeout: 6))
        XCTAssertTrue(save.wait(for: \.isHittable, toEqual: true, timeout: 6))
        save.tap()
        if !key.waitForNonExistence(timeout: 3), save.isHittable { save.tap() }
        XCTAssertTrue(key.waitForNonExistence(timeout: 6))
        XCTAssertTrue(app.buttons["model-auto"].waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["next-destination"].label.contains("OpenRouter"))
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        tab("设置")
        let configure = app.buttons["configure-OpenRouter"]
        if !configure.isHittable { app.swipeUp() }
        XCTAssertTrue(configure.wait(for: \.isHittable, toEqual: true, timeout: 6))
        XCTAssertTrue(configure.label.contains("管理密钥"))
        configure.tap()
        let delete = app.buttons["移除密钥"].firstMatch
        if !delete.waitForExistence(timeout: 4), configure.isHittable { configure.tap() }
        XCTAssertTrue(delete.wait(for: \.isHittable, toEqual: true, timeout: 7))
        delete.tap()
        let remove = app.buttons["confirm-remove-key"].firstMatch
        if remove.waitForExistence(timeout: 2) { remove.tap() }
        else { app.buttons["移除密钥"].firstMatch.tap() }
        XCTAssertTrue(app.secureTextFields.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue(configure.waitForExistence(timeout: 5))
        XCTAssertTrue(configure.label.contains("配置密钥"))
        tab("聊天")
        XCTAssertTrue(app.staticTexts["next-destination"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["next-destination"].label.contains("仅在本机"))
    }

    func testHistory24() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults", "-journalSample"]
        app.launch()
        tab("查词")
        let history = app.buttons["查询历史"]
        XCTAssertTrue(history.wait(for: \.isHittable, toEqual: true, timeout: 12))
        history.tap()
        let three = app.segmentedControls.buttons["近 3 天"]
        if !three.waitForExistence(timeout: 4), history.isHittable { history.tap() }
        XCTAssertTrue(three.waitForExistence(timeout: 8))
        capture("RecentSearch")
        three.tap()
        let row = app.buttons["history-es:pan"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("× 5"))
        XCTAssertFalse(app.buttons["history-es:cita"].firstMatch.exists)
        app.segmentedControls.buttons["近 7 天"].tap()
        XCTAssertTrue(app.buttons["history-es:cita"].firstMatch.waitForExistence(timeout: 5))
        row.swipeLeft()
        if app.buttons["delete-history"].firstMatch.waitForExistence(timeout: 1) {
            app.buttons["delete-history"].firstMatch.tap()
        }
        XCTAssertTrue(row.waitForNonExistence(timeout: 5))
        app.buttons["关闭"].tap()
        openJournal()
        XCTAssertTrue(app.buttons["timeline-es:pan"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["timeline-es:pan"].label.contains("× 0"))
    }

    func testQuota24() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults", "-testChatAPI", "-testQuota"]
        app.launch()
        tab("查词")
        search("basura")
        app.buttons["ask-word"].tap()
        XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
        app.buttons["send"].tap()
        XCTAssertTrue(app.staticTexts["API 额度已用完或请求受限。"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["离线词典讲解"].exists)
        capture("Quota")
        openModels()
        pick("device")
        XCTAssertTrue(app.buttons["choose-model"].label.contains("本机 AI"))
        closePractice()
        app.navigationBars.buttons.firstMatch.tap()
        tab("聊天")
        XCTAssertTrue(app.buttons["choose-model"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["choose-model"].label.contains("本机 AI"))
    }

    func testAppointment() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launch()
        tab("查词")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        field.tap()
        field.typeText("appointment")
        app.buttons["查询"].tap()
        XCTAssertTrue(app.buttons["sense-1"].waitForExistence(timeout: 5))
        app.buttons["sense-1"].tap()
        app.buttons["预约"].tap()
        XCTAssertTrue(app.buttons["sense-3"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["sense-picker"].exists)
        XCTAssertTrue(app.buttons["filter-all"].isSelected)
        capture("Meanings")
        XCTAssertTrue(app.buttons["appointment"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["我想预约看牙。"].exists)
        XCTAssertFalse(app.staticTexts["我可以把预约改到周五吗？"].exists)
        capture("Appointment")
        app.buttons["expand-examples"].tap()
        XCTAssertTrue(app.staticTexts["我可以把预约改到周五吗？"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["没有预约也可以进去吗？"].exists)
        app.buttons["expand-examples"].tap()
        app.buttons["target-it"].tap()
        XCTAssertTrue(app.buttons["appuntamento"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Vorrei prendere un appuntamento con il dentista."].exists)
        app.buttons["target-es"].tap()
        XCTAssertTrue(app.buttons["cita"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["appointment"].exists)
        XCTAssertTrue(app.staticTexts["Quisiera pedir cita con el dentista."].exists)
        capture("Spanish")
        app.buttons["sense-3"].tap()
        XCTAssertTrue(app.buttons["filter-3"].isSelected)
        XCTAssertTrue(app.buttons["reservar"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Quisiera reservar una mesa para dos."].exists)
        XCTAssertFalse(app.staticTexts["Quisiera pedir cita con el dentista."].exists)
        capture("SenseExamples")
        app.buttons["expand-examples-3"].tap()
        app.buttons["filter-all"].tap()
        XCTAssertTrue(app.buttons["filter-all"].isSelected)
        XCTAssertTrue(app.staticTexts["Quisiera pedir cita con el dentista."].waitForExistence(timeout:4))
    }
    func testSpanishAndChat() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launch()
        tab("查词")
        search("cita")
        app.buttons["sense-1"].tap()
        XCTAssertTrue(app.buttons["预约"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["target-en"].wait(for: \.isHittable, toEqual: true, timeout: 5))
        app.buttons["target-en"].tap()
        XCTAssertTrue(app.buttons["appointment"].waitForExistence(timeout: 5))
        let original = app.staticTexts["Quisiera pedir cita con el dentista."]
        XCTAssertTrue(original.exists)
        XCTAssertTrue(app.staticTexts["I'd like to make an appointment with the dentist."].exists)
        capture("SpanishToEnglish")
        app.buttons["target-it"].tap()
        XCTAssertTrue(original.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Vorrei prendere un appuntamento con il dentista."].exists)
        capture("SpanishToItalian")
        app.buttons["ask-word"].tap()
        XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
        XCTAssertTrue((app.descendants(matching: .any)["prompt"].firstMatch.value as? String ?? "").contains("Come si usa"))
        capture("Chat")
    }
    func testInterfaceAndDaily() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults"]
        app.launch()
        app.tabBars.buttons["设置"].tap()
        app.buttons["interface-language"].tap()
        app.buttons["English"].tap()
        XCTAssertTrue(app.tabBars.buttons["Search"].waitForExistence(timeout: 4))
        app.buttons["daily-language"].tap()
        app.buttons["Italiano"].tap()
        capture("Language")
        app.tabBars.buttons["Search"].tap()
        XCTAssertTrue(app.buttons["Explore"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.staticTexts["daily-source"].label, "IT")
        capture("EnglishHome")
        app.buttons["Explore"].tap()
        XCTAssertTrue(app.buttons["daily-compare"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Usage tip"].exists)
        XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
        XCTAssertTrue((app.descendants(matching: .any)["prompt"].firstMatch.value as? String ?? "").contains("When can I"))
        XCTAssertTrue(app.buttons["study-language"].label.contains("Italiano"))
        capture("DailyChat")
        app.buttons["Quiz me"].tap()
        XCTAssertTrue((app.descendants(matching: .any)["prompt"].firstMatch.value as? String ?? "").contains("fill-in-the-blank"))
        capture("DailyPrompt")
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Settings"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.staticTexts["daily-source"].label, "IT")
        let settings = app.tabBars.buttons["Settings"]
        XCTAssertTrue(settings.wait(for: \.isHittable, toEqual: true, timeout: 5))
        settings.tap()
        if !settings.wait(for: \.isSelected, toEqual: true, timeout: 3) { settings.tap() }
        XCTAssertTrue(app.buttons["daily-explanation"].waitForExistence(timeout: 5))
        app.buttons["daily-explanation"].tap()
        XCTAssertTrue(app.buttons["Español"].waitForExistence(timeout: 5))
        app.buttons["Español"].tap()
        app.tabBars.buttons["Search"].tap()
        app.buttons["Explore"].tap()
        XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
        XCTAssertTrue((app.descendants(matching: .any)["prompt"].firstMatch.value as? String ?? "").contains("Cuándo puedo"))
        XCTAssertTrue(app.buttons["study-language"].label.contains("Italiano"))
        app.buttons["Done"].firstMatch.tap()
        search("decir")
        XCTAssertTrue(app.buttons["ask-word"].wait(for: \.isHittable, toEqual: true, timeout: 5))
        app.buttons["ask-word"].tap()
        XCTAssertTrue(app.buttons["study-language"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["study-language"].label.contains("Italiano"))
        capture("DailyStudy")
    }
    func testBasura() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launch()
        tab("查词")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        field.tap()
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) { field.tap() }
        field.typeText("basura")
        app.buttons["查询"].tap()
        for (code, term, first, fifth) in [
            ("zh","垃圾","你出去的时候能顺便把垃圾带出去吗？","请别把垃圾留在海滩上。"),
            ("en","garbage","Can you take out the garbage on your way out?","Please don't leave garbage on the beach."),
            ("it","spazzatura","Puoi portare fuori la spazzatura quando esci?","Per favore, non lasciare la spazzatura in spiaggia.")
        ] {
            if code != "zh" {
                XCTAssertTrue(app.buttons["word-top"].waitForExistence(timeout:4))
                app.buttons["word-top"].tap()
            }
            app.buttons["target-" + code].tap()
            app.buttons["sense-1"].tap()
            XCTAssertTrue(app.buttons[term].waitForExistence(timeout: 4))
            XCTAssertTrue(app.staticTexts["¿Puedes sacar la basura cuando salgas?"].exists)
            XCTAssertTrue(app.staticTexts[first].exists)
            XCTAssertFalse(app.staticTexts[fifth].exists)
            if code == "zh" { capture("Basura") }
            app.buttons["expand-examples"].tap()
            XCTAssertTrue(app.staticTexts[fifth].waitForExistence(timeout: 3))
            XCTAssertFalse(app.buttons["重试"].exists)
            app.buttons["expand-examples"].tap()
        }
    }
    #if targetEnvironment(simulator)
    func testOfflineExplanation() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launch()
        tab("查词")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        field.tap()
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) { field.tap() }
        field.typeText("basura")
        app.buttons["查询"].tap()
        XCTAssertTrue(app.buttons["垃圾"].waitForExistence(timeout: 5))
        app.buttons["ask-word"].tap()
        XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
        app.buttons["send"].tap()
        XCTAssertTrue(app.staticTexts["离线词典讲解"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "tirar algo a la basura")).firstMatch.exists)
        capture("Offline")
    }
    private func closePractice() {
        let done = app.navigationBars.buttons["完成"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        if !app.buttons["send"].waitForNonExistence(timeout: 3), done.isHittable { done.tap() }
        XCTAssertTrue(app.buttons["send"].waitForNonExistence(timeout: 6))
        XCTAssertTrue(app.buttons["ask-word"].wait(for: \.isHittable, toEqual: true, timeout: 7))
    }
    func testMemory() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launch()
        tab("查词")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        field.tap()
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) { field.tap() }
        field.typeText("basura")
        app.buttons["查询"].tap()
        XCTAssertTrue(app.buttons["垃圾"].waitForExistence(timeout: 6))
        app.buttons["ask-word"].tap()
        XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
        app.buttons["send"].tap()
        XCTAssertTrue(app.staticTexts["离线词典讲解"].waitForExistence(timeout: 5))
        closePractice()
        app.buttons["ask-word"].tap()
        let old = app.staticTexts["之前的对话 · 左滑折叠或删除，右滑展开"]
        XCTAssertTrue(old.waitForExistence(timeout: 6))
        capture("Memory")
        let answer = app.staticTexts["离线词典讲解"]
        app.buttons["collapse-1"].tap()
        XCTAssertTrue(app.buttons["collapsed-1"].waitForExistence(timeout: 5))
        // A fresh launch must restore the folded row from SQLite.
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        tab("查词")
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        field.tap()
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) { field.tap() }
        field.typeText("basura")
        app.buttons["查询"].tap()
        XCTAssertTrue(app.buttons["垃圾"].waitForExistence(timeout: 6))
        app.buttons["ask-word"].tap()
        XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["collapsed-1"].waitForExistence(timeout: 5))
        capture("Folded")
        app.buttons["collapsed-1"].tap()
        if app.buttons["unfold-turn"].waitForExistence(timeout: 1) { app.buttons["unfold-turn"].tap() }
        XCTAssertTrue(answer.waitForExistence(timeout: 5))
        let cell = app.cells.containing(.button, identifier: "collapse-1").firstMatch
        cell.swipeLeft()
        if app.buttons["fold-turn"].waitForExistence(timeout: 1) { app.buttons["fold-turn"].tap() }
        XCTAssertTrue(app.buttons["collapsed-1"].waitForExistence(timeout: 5))
        app.buttons["collapsed-1"].tap()
        XCTAssertTrue(answer.waitForExistence(timeout: 5))
    }
    func testThreadLayout() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults", "-previewThread"]
        app.launch()
        app.tabBars.buttons["设置"].tap()
        app.buttons["daily-language"].tap()
        app.buttons["Italiano"].tap()
        app.tabBars.buttons["查词"].tap()
        for _ in 0..<7 where app.staticTexts["daily-line"].label != "Buon viaggio!" {
            app.buttons["换一句"].tap()
        }
        XCTAssertEqual(app.staticTexts["daily-line"].label, "Buon viaggio!")
        app.buttons["open-daily"].tap()
        XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["如果是去上班呢？"].exists)
        capture("Thread")
    }
    #endif
    func testChangeSource() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launch()
        tab("查词")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        field.tap()
        field.typeText("latte")
        app.buttons["查询"].tap()
        XCTAssertTrue(app.buttons["牛奶"].waitForExistence(timeout: 5))
        app.buttons["英语"].tap()
        XCTAssertTrue(app.buttons["拿铁"].waitForExistence(timeout: 5))
        app.buttons["拿铁"].tap()
        app.buttons["target-it"].tap()
        XCTAssertTrue(app.buttons["caffè latte"].waitForExistence(timeout: 5))
        #if targetEnvironment(simulator)
        app.buttons["ask-word"].tap()
        XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
        app.buttons["send"].tap()
        XCTAssertTrue(app.staticTexts["请在支持 Apple 智能的真机上使用。"].waitForExistence(timeout: 5))
        #endif
    }
    #if targetEnvironment(simulator)
    func testLegacy() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults", "-legacySaved"]
        app.launch()
        openJournal()
        XCTAssertTrue(app.staticTexts["日期未知"].waitForExistence(timeout: 5))
        let cell = app.buttons["timeline-es:pan"]
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        XCTAssertTrue(cell.label.contains("× 0"))
        showTopics()
        XCTAssertTrue(app.buttons["topic-food"].waitForExistence(timeout: 5))
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        openJournal()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
    }

    func testCardCache() {
        continueAfterFailure = false
        let word = "the little nexa" + String(UUID().uuidString.prefix(6)).lowercased()
        app.launchEnvironment["QUATTRO_CARD_WORD"] = word
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-testChatAPI","-testModels","-sampleCard"]
        app.launch()
        tab("查词")
        XCTAssertTrue(app.buttons["测试词条"].firstMatch.waitForExistence(timeout:12))
        app.buttons["target-it"].tap()
        XCTAssertTrue(app.buttons["prova"].firstMatch.waitForExistence(timeout:8))
        app.terminate()
        app.launchArguments = ["-uiTesting","-testChatAPI","-testModels"]
        app.launch()
        tab("查词")
        XCTAssertTrue(app.buttons["测试词条"].firstMatch.waitForExistence(timeout:10))
    }

    func testJournalLanguage() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-journalSample"]
        app.launch()
        openJournal()
        showTopics()
        let menu = app.buttons["journal-language"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout:10))
        menu.tap()
        let spanish = app.buttons.matching(NSPredicate(format:"label BEGINSWITH 'Español'")).firstMatch
        XCTAssertTrue(spanish.waitForExistence(timeout:8))
        spanish.tap()
        let baking = app.buttons["topic-baking"]
        XCTAssertTrue(baking.waitForExistence(timeout:8))
        XCTAssertFalse(app.buttons["topic-animals"].exists)
        capture("JournalSpanish")
        menu.tap()
        app.buttons["全部语言"].firstMatch.tap()
        XCTAssertTrue(app.buttons["topic-animals"].waitForExistence(timeout:8))
    }

    func testJournal() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults", "-journalSample"]
        app.launch()
        openJournal()
        let today = Calendar.current.component(.day, from: Date())
        let cell = app.buttons["journal-day-\(today)"]
        XCTAssertTrue(cell.waitForExistence(timeout: 6))
        capture("Journal")
        cell.tap()
        let visits = app.buttons["timeline-es:pan"]
        XCTAssertTrue(visits.waitForExistence(timeout: 5))
        XCTAssertTrue(visits.label.contains("5"))
        visits.tap()
        XCTAssertTrue(app.staticTexts["visit-total"].waitForExistence(timeout: 5))
        capture("Visits")
        app.buttons["完成"].tap()
        app.buttons["previous-month"].tap()
        app.buttons["next-month"].tap()
        showTopics()
        XCTAssertTrue(app.buttons["topic-food"].waitForExistence(timeout: 5))
        capture("Topics")
        app.buttons["topic-baking"].tap()
        XCTAssertTrue(app.buttons["review-es:pan"].waitForExistence(timeout: 5))
        app.buttons["review-es:pan"].tap()
        XCTAssertTrue(app.buttons["面包"].waitForExistence(timeout: 6))
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        openJournal()
        showTopics()
        app.buttons["topic-food"].tap()
        XCTAssertTrue(visits.waitForExistence(timeout: 6))
        XCTAssertTrue(visits.label.contains("6"))
    }
    #endif
    func testSearchAndSave() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launch()
        tab("查词")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        capture("Home")
        field.tap()
        field.typeText("water")
        app.buttons["查询"].tap()
        XCTAssertTrue(app.buttons["target-it"].waitForExistence(timeout: 6))
        capture("Result")
        XCTAssertTrue(app.buttons["水"].exists)
        XCTAssertFalse(app.buttons["acqua"].exists)
        app.buttons["target-it"].tap()
        XCTAssertTrue(app.buttons["acqua"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["水"].exists)
        XCTAssertLessThan(app.buttons["target-zh"].frame.minX,app.buttons["target-it"].frame.minX)
        app.buttons["加入词迹"].tap()
        app.buttons["save-topics"].tap()
        openJournal()
        XCTAssertTrue(app.buttons["编辑收藏"].firstMatch.waitForExistence(timeout: 5))
        app.tabBars.buttons["设置"].tap()
        XCTAssertTrue(app.staticTexts["中文"].waitForExistence(timeout: 5))
        capture("Settings")
        let first = app.staticTexts["中文"]
        let last = app.staticTexts["西班牙语"]
        let x = app.frame.width - 47
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(.init(dx: x, dy: first.frame.midY)).press(forDuration: 0.6,
            thenDragTo: origin.withOffset(.init(dx: x, dy: last.frame.midY + 9)), withVelocity: .slow, thenHoldForDuration: 0.6)
        XCTAssertGreaterThan(first.frame.minY, last.frame.minY)
        app.tabBars.buttons["查词"].tap()
        XCTAssertTrue(app.buttons["acqua"].waitForExistence(timeout: 4))
        XCTAssertGreaterThan(app.buttons["target-zh"].frame.minX, app.buttons["target-es"].frame.minX)
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        app.tabBars.buttons["设置"].tap()
        XCTAssertGreaterThan(first.frame.minY, last.frame.minY)
    }
}

extension QuattroUITests {
    private func openVerb(_ word: String, english: Bool = false) {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launch()
        tab("查词")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        field.tap()
        if !app.keyboards.firstMatch.waitForExistence(timeout: 5) { field.tap() }
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout:5))
        field.typeText(word)
        XCTAssertEqual(field.value as? String, word)
        field.typeText("\n")
        let launcher = app.buttons["open-verbs"]
        XCTAssertTrue(launcher.wait(for: \.isHittable, toEqual: true, timeout: 10))
        if english {
            let tab = app.buttons["target-en"]
            XCTAssertTrue(tab.wait(for: \.isHittable, toEqual: true, timeout: 5))
            tab.tap()
            XCTAssertTrue(tab.wait(for: \.isSelected, toEqual: true, timeout: 5))
        }
        let expected = ["quiero":("querer","第一人称单数"),"capisco":("capire","第一人称单数"),
                        "went":("go","所有人称"),"fui":("ir","ser")]
        if let pair = expected[word] {
            XCTAssertEqual(app.staticTexts["word-headword"].label,pair.0)
            XCTAssertTrue(app.staticTexts["word-inflection"].label.contains(pair.1))
        }
        if english { capture("VerbCard") }
        app.buttons["open-verbs"].tap()
        XCTAssertTrue(app.buttons["tense-present"].waitForExistence(timeout: 5))
    }

    func testVerb() {
        openVerb("quiero", english: true)
        XCTAssertTrue(app.textViews["verb-example"].waitForExistence(timeout: 4))
        XCTAssertEqual(app.staticTexts["verb-lemma"].label, "querer")
        XCTAssertEqual(app.textViews["verb-example"].value as? String, "Quiero aprender italiano.")
        XCTAssertEqual(app.textViews["verb-translation"].value as? String, "I want to learn Italian.")
        capture("Verb")
        app.buttons["tense-past"].tap()
        XCTAssertEqual(app.textViews["verb-translation"].value as? String, "Yesterday I wanted to call you.")
        app.buttons["verb-ask"].tap()
        XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
        XCTAssertTrue((app.descendants(matching: .any)["prompt"].firstMatch.value as? String ?? "").contains("when to use"))
        capture("VerbAI")
    }
    func testVerbLanguages() {
        openVerb("capisco")
        XCTAssertEqual(app.staticTexts["verb-lemma"].label, "capire")
        XCTAssertEqual(app.textViews["verb-translation"].value as? String, "我明白你的意思。")
        capture("ItalianVerb")
    }
    func testEnglishVerb() {
        openVerb("went")
        XCTAssertEqual(app.staticTexts["verb-lemma"].label, "go")
        XCTAssertEqual(app.textViews["verb-translation"].value as? String, "昨天我去了市场。")
        capture("EnglishVerb")
    }
    func testVerbAmbiguity() {
        openVerb("fui")
        XCTAssertEqual(app.staticTexts["verb-lemma"].label, "ir")
        app.buttons["verb-es:ser"].tap()
        XCTAssertEqual(app.staticTexts["verb-lemma"].label, "ser")
        XCTAssertEqual(app.textViews["verb-translation"].value as? String, "我第一个到。")
        capture("AmbiguousVerb")
    }
}

extension QuattroUITests {
    func testResourceList() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launch()
        app.tabBars.buttons["设置"].tap()
        let button = app.buttons["offline-resources"]
        if !button.isHittable { app.swipeUp() }
        button.tap()
        XCTAssertTrue(app.navigationBars["离线资源"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["offline-Atlas"].firstMatch.exists)
        capture("Resources")
        XCTAssertTrue(app.descendants(matching: .any)["offline-Lexicon"].firstMatch.exists)
        XCTAssertTrue(app.descendants(matching: .any)["offline-Verbs"].firstMatch.exists)
    }
}

extension QuattroUITests {
    func testPracticeFlow() {
        openVerb("decir")
        XCTAssertTrue(app.buttons["tense-present"].isSelected)
        XCTAssertLessThan(abs(app.buttons["tense-present"].frame.midY - app.buttons["tense-past"].frame.midY), 5)
        app.buttons["tense-past"].tap()
        XCTAssertTrue(app.buttons["tense-past"].isSelected)
        XCTAssertEqual(app.textViews["verb-example"].value as? String, "Ayer dije la verdad.")
        XCTAssertFalse(app.textViews["verb-example-4"].exists)
        capture("VerbTabs")
        app.buttons["verb-expand"].tap()
        XCTAssertTrue(app.textViews["verb-example-4"].waitForExistence(timeout: 4))
        app.swipeUp()
        capture("VerbFive")
        let sentence = app.textViews["verb-example-2"]
        if !sentence.isHittable { app.swipeUp() }
        XCTAssertEqual(sentence.value as? String,"Ana me dijo que llegaría tarde.")
        app.buttons["ask-verb-example-2"].tap()
        XCTAssertTrue(app.staticTexts["quoted-example"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["quoted-example"].label, "Ana me dijo que llegaría tarde.")
        capture("AskExample")
        app.buttons["send"].tap()
        app.buttons["完成"].firstMatch.tap()
        app.buttons["完成"].firstMatch.tap()
        app.buttons["ask-word"].tap()
        XCTAssertTrue(app.buttons["role-play"].waitForExistence(timeout: 5))
        app.buttons["role-play"].tap()
        let field = app.descendants(matching: .any)["prompt"].firstMatch
        XCTAssertTrue((field.value as? String ?? "").contains("西班牙语"))
        app.buttons["send"].tap()
        XCTAssertTrue(app.staticTexts["spoken-original"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["spoken-original"].label.contains("decir"))
        XCTAssertTrue(app.staticTexts["spoken-translation"].label.contains("安娜"))
        capture("Practice")
        app.buttons["完成"].firstMatch.tap()
        app.buttons["open-verbs"].tap()
        app.buttons["verb-ask"].tap()
        XCTAssertTrue(app.staticTexts["spoken-original"].waitForExistence(timeout: 5))
        capture("SharedChat")
    }
    func testPickStats() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-journalSample"]
        app.launch()
        tab("查词")
        XCTAssertTrue(app.buttons["open-daily"].waitForExistence(timeout: 10))
        app.swipeUp()
        capture("Picks")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "查询 ×")).firstMatch.exists)
    }
    func testExampleRoutes() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults"]
        app.launch()
        tab("查词")
        app.buttons["open-daily"].tap()
        app.buttons["ask-context"].tap()
        XCTAssertTrue(app.staticTexts["quoted-example"].waitForExistence(timeout: 4))
        app.buttons["完成"].tap()
        let field = app.textFields.firstMatch
        field.tap()
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) { field.tap() }
        field.typeText("basura")
        app.buttons["查询"].tap()
        app.buttons["sense-1"].tap()
        let example = app.buttons["word-example-0"]
        XCTAssertTrue(example.waitForExistence(timeout: 6))
        if example.frame.maxY > app.frame.height - 110 { app.swipeUp() }
        XCTAssertTrue(example.wait(for: \.isHittable, toEqual: true, timeout: 5))
        example.tap()
        XCTAssertTrue(app.staticTexts["quoted-example"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["quoted-example"].label.contains("basura"))
    }
}

extension QuattroUITests {
    private func search(_ word: String) {
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        if !app.keyboards.firstMatch.waitForExistence(timeout: 2) { field.tap() }
        field.typeText(word)
        let submit = app.buttons["查询"]
        if submit.exists { submit.tap() } else { app.buttons["arrow.right"].firstMatch.tap() }
        XCTAssertTrue(app.buttons["ask-word"].waitForExistence(timeout: 6))
    }

    func testRememberStudyChoice() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults"]
        app.launch()
        let picker = app.buttons["study-language"].firstMatch
        func expect(_ name:String) {
            XCTAssertTrue(picker.wait(for:\.isHittable,toEqual:true,timeout:25))
            let match = NSPredicate(format:"label CONTAINS %@",name)
            XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:match,object:picker)],timeout:10),.completed)
        }
        expect("Español")
        picker.tap()
        let italian = app.buttons["Italiano"].firstMatch
        XCTAssertTrue(italian.waitForExistence(timeout:8))
        italian.tap()
        expect("Italiano")
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        expect("Italiano")
        picker.tap()
        let auto = app.buttons["Auto"].firstMatch
        XCTAssertTrue(auto.waitForExistence(timeout:8))
        auto.tap()
        expect("Auto")
        app.terminate()
        app.launch()
        expect("Auto")
    }

    func testStudyLanguage() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launch()
        tab("查词")
        search("appointment")
        app.buttons["预约"].tap()
        XCTAssertTrue(app.buttons["appointment"].waitForExistence(timeout: 5))
        // A Chinese query, Italian page and Spanish study language.
        app.buttons["target-it"].tap()
        XCTAssertTrue(app.buttons["appuntamento"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["ask-word"].wait(for: \.isHittable, toEqual: true, timeout: 5))
        app.buttons["ask-word"].tap()
        let picker = app.buttons["study-language"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        XCTAssertTrue(picker.label.contains("Español"))
        let prompt = app.descendants(matching: .any)["prompt"].firstMatch
        XCTAssertTrue((prompt.value as? String ?? "").contains("Come si usa"))
        XCTAssertEqual(app.staticTexts["study-term"].label, "cita")
        capture("GuidedItalian")
        // The toolbar menu can still be animating while the next button already exists.
        func openStudyOptions(_ option: String) {
            XCTAssertTrue(picker.wait(for: \.isHittable, toEqual: true, timeout: 5))
            picker.tap()
            let choice = app.buttons[option]
            if !choice.waitForExistence(timeout: 4) {
                picker.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.55)).tap()
            }
            XCTAssertTrue(choice.wait(for: \.isHittable, toEqual: true, timeout: 5))
        }
        openStudyOptions("English")
        XCTAssertTrue(app.buttons["Español"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["自动 · 双语对照"].exists)
        capture("LanguagePicker")
        app.buttons["English"].tap()
        XCTAssertTrue(picker.label.contains("English"))
        XCTAssertTrue((prompt.value as? String ?? "").contains("Come si usa"))
        openStudyOptions("Español")
        app.buttons["Español"].tap()
        app.buttons["role-play"].tap()
        XCTAssertTrue((prompt.value as? String ?? "").contains("Simula un dialogo"))
        XCTAssertTrue((prompt.value as? String ?? "").contains("spagnolo"))
        app.buttons["send"].tap()
        let spoken = app.staticTexts["spoken-original"]
        XCTAssertTrue(spoken.waitForExistence(timeout: 4))
        XCTAssertTrue(spoken.label.contains("cita"))
        XCTAssertTrue(app.staticTexts["spoken-translation"].label.contains("Come useresti"))
        XCTAssertTrue(app.staticTexts["explanation-language"].label.contains("Italiano"))
        capture("GuidedPractice")
        capture("StudyRole")
        app.buttons["完成"].firstMatch.tap()
        app.buttons["target-es"].tap()
        app.buttons["cita"].tap()
        XCTAssertTrue(app.buttons["预约"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["ask-word"].wait(for: \.isHittable, toEqual: true, timeout: 5))
        app.buttons["ask-word"].tap()
        XCTAssertTrue(picker.waitForExistence(timeout: 4))
        XCTAssertTrue(picker.label.contains("Español"))
        XCTAssertEqual(app.staticTexts["study-term"].label, "cita")
        XCTAssertTrue((prompt.value as? String ?? "").contains("这个词怎么用"))
        capture("StudyLanguage")
        app.buttons["send"].tap()
        XCTAssertTrue(app.staticTexts["离线词典讲解"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["study-answer"].label.contains("cita"))
        XCTAssertTrue(app.staticTexts["study-explanation"].label.contains("预约"))
        capture("StudyReverse")
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        tab("查词")
        search("decir")
        XCTAssertTrue(app.buttons["ask-word"].wait(for: \.isHittable, toEqual: true, timeout: 5))
        app.buttons["ask-word"].tap()
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        XCTAssertTrue(picker.label.contains("Español"))
        prompt.tap()
        prompt.typeText(" Roma")
        openStudyOptions("Italiano")
        app.buttons["Italiano"].tap()
        XCTAssertTrue(picker.label.contains("Italiano"))
        XCTAssertTrue((prompt.value as? String ?? "").contains("Roma"))
        app.buttons["完成"].firstMatch.tap()
        XCTAssertTrue(app.buttons["ask-word"].wait(for: \.isHittable, toEqual: true, timeout: 5))
        app.buttons["ask-word"].tap()
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        XCTAssertTrue(picker.label.contains("Español"))
    }

    func testLongText() throws {
        continueAfterFailure = false
        let query = "Could I move my appointment to Friday morning if you still have a time available"
        let spanish = "Si todavía tienen una hora libre, ¿podría cambiar mi cita al viernes por la mañana?"
        let translations = ["en:" + query.lowercased() + "|es|": spanish,
                            "en:" + query.lowercased() + "|zh|": "如果星期五上午还有空位，我可以把预约改到那时候吗？",
                            "en:" + query.lowercased() + "|it|": "Se avete ancora un posto libero, posso spostare il mio appuntamento a venerdì mattina?"]
        app.launchArguments = ["-uiTesting", "-resetTestDefaults"]
        app.launchEnvironment["QUATTRO_TEST_TRANSLATIONS"] = String(decoding: try JSONEncoder().encode(translations), as: UTF8.self)
        app.launch()
        tab("查词")
        search(query)
        XCTAssertTrue(app.buttons["target-es"].wait(for: \.isHittable, toEqual: true, timeout: 5))
        app.buttons["target-es"].tap()
        XCTAssertTrue(app.buttons["target-es"].wait(for: \.isSelected, toEqual: true, timeout: 4))
        XCTAssertTrue(app.buttons[spanish].waitForExistence(timeout: 4))
        let original = app.staticTexts[query]
        XCTAssertTrue(original.exists)
        XCTAssertLessThan(original.frame.height, 155)
        XCTAssertLessThan(app.buttons[spanish].frame.height, 145)
        XCTAssertGreaterThan(app.buttons[spanish].frame.height, 45)
        XCTAssertTrue(app.buttons[spanish].isHittable)
        capture("LongText")
        app.buttons["ask-word"].tap()
        XCTAssertTrue(app.staticTexts["study-term"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["study-term"].label, query)
        capture("LongChat")
    }
}

extension QuattroUITests {
    func testInterests() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-sampleDaily"]
        app.launch()
        tab("查词")
        let topic = app.buttons["daily-topic"]
        XCTAssertTrue(topic.waitForExistence(timeout:12))
        app.tabBars.buttons["设置"].tap()
        let menu = app.buttons["daily-interests"]
        if !menu.isHittable { app.swipeUp() }
        menu.tap()
        let all = app.buttons["interest-all"]
        XCTAssertTrue(all.waitForExistence(timeout:5))
        all.tap()
        let done = app.buttons["interest-done"]
        XCTAssertFalse(done.isEnabled)
        let football = app.buttons["interest-football"]
        let music = app.buttons["interest-music"]
        football.tap()
        music.tap()
        XCTAssertTrue(football.isSelected && music.isSelected)
        XCTAssertFalse(app.buttons["interest-sport"].isSelected)
        capture("Interests")
        music.tap()
        done.tap()
        app.tabBars.buttons["查词"].tap()
        XCTAssertTrue(app.staticTexts["daily-publisher"].waitForExistence(timeout:5))
        XCTAssertEqual(topic.label,"足球")
        capture("FootballHome")
        app.buttons["open-daily"].tap()
        XCTAssertTrue(app.descendants(matching:.any)["daily-article"].firstMatch.waitForExistence(timeout:5))
        capture("DailyNews")
        XCTAssertTrue(app.textViews["reading-term"].waitForExistence(timeout:5))
        XCTAssertTrue(app.textViews["reading-pattern"].exists)
        app.swipeUp(velocity:.slow)
        capture("Brief")
        app.buttons["完成"].firstMatch.tap()
        app.buttons["换一句"].tap()
        XCTAssertEqual(topic.label,"足球")
        XCTAssertTrue(app.staticTexts["daily-offline"].waitForExistence(timeout:5))
        topic.tap()
        XCTAssertTrue(football.waitForExistence(timeout:5))
        music.tap()
        football.tap()
        let toggle = app.switches["interest-news"].firstMatch
        if !toggle.isHittable { app.swipeUp() }
        toggle.coordinate(withNormalizedOffset:CGVector(dx:0.9,dy:0.5)).tap()
        done.tap()
        XCTAssertTrue(topic.waitForExistence(timeout:6))
        XCTAssertEqual(topic.label,"音乐")
        let sentence = app.staticTexts["daily-line"].label
        capture("MusicHome")
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        tab("查词")
        XCTAssertTrue(topic.waitForExistence(timeout:8))
        XCTAssertEqual(topic.label,"音乐")
        XCTAssertEqual(app.staticTexts["daily-line"].label,sentence)
        topic.tap()
        XCTAssertTrue(music.waitForExistence(timeout:5))
        XCTAssertTrue(music.isSelected)
        XCTAssertEqual(toggle.value as? String,"0")
    }
}

extension QuattroUITests {
    func testImageStrip() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-testImageStrip"]
        app.launch()
        tab("查词")
        let field = app.textFields["输入单词或短语"]
        if !field.waitForExistence(timeout:6) { tab("查词") }
        XCTAssertTrue(field.wait(for: \.isHittable,toEqual:true,timeout:10))
        search("fork")
        let strip = app.buttons["image-strip"].firstMatch
        XCTAssertTrue(strip.waitForExistence(timeout:24))
        XCTAssertEqual(strip.frame.width,534,accuracy:2)
        capture("FiveImages")
        let row = app.scrollViews["images-scroll"].firstMatch
        row.swipeLeft()
        XCTAssertFalse(app.staticTexts["image-results"].exists)
        row.swipeLeft()
        XCTAssertTrue(app.staticTexts["image-results"].waitForExistence(timeout:8))
    }

    func testSynonymLayout() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults"]
        app.launch()
        tab("查词")
        search("entender")
        app.buttons["target-en"].firstMatch.tap()
        let words = app.textViews.matching(identifier:"source-近义词")
        let first = words.element(boundBy:0)
        let second = words.element(boundBy:1)
        for _ in 0..<4 where !first.isHittable { app.swipeUp() }
        XCTAssertTrue(second.waitForExistence(timeout:10))
        XCTAssertEqual(first.frame.minY,second.frame.minY,accuracy:2)
        XCTAssertLessThan(first.frame.maxX,second.frame.minX)
        capture("Synonyms")
    }

    func testDefinitionMenu() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults"]
        app.launch()
        tab("查词")
        search("appointment")
        app.buttons["sense-1"].firstMatch.tap()
        let definition = app.textViews["definition"].firstMatch
        XCTAssertTrue(definition.waitForExistence(timeout:12))
        if !definition.isHittable { app.swipeUp() }
        XCTAssertTrue(definition.wait(for:\.isHittable,toEqual:true,timeout:10))
        let height = definition.frame.height
        definition.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:12,dy:10)).press(forDuration:1.0)
        XCTAssertTrue(app.buttons["lookup-selection"].waitForExistence(timeout:8))
        XCTAssertTrue(app.buttons["read-selection"].exists)
        let selection = app.buttons["lookup-selection"]
        XCTAssertTrue(selection.waitForExistence(timeout:6))
        XCTAssertTrue(app.buttons["clear-selection"].exists)
        XCTAssertLessThan(selection.frame.minY - definition.frame.maxY,12)
        XCTAssertEqual(definition.frame.height,height,accuracy:1)
        capture("BeforeDefinitionLookup")
        app.buttons["lookup-selection"].tap()
        capture("AfterDefinitionLookup")
        XCTAssertTrue(app.buttons["切换来源 中文"].firstMatch.waitForExistence(timeout:15))
        XCTAssertTrue(selection.waitForNonExistence(timeout:6))
    }

    func testTableware() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-legacyUtensils"]
        app.launch()
        openJournal()
        showTopics()
        XCTAssertTrue(app.buttons["topic-objects"].waitForExistence(timeout:6))
        XCTAssertFalse(app.buttons["topic-other"].exists)
        app.buttons["topic-tableware"].tap()
        for word in ["刀","筷子","叉子"] {
            XCTAssertTrue(app.buttons["review-zh:" + word].waitForExistence(timeout:5))
        }
        capture("Tableware")
    }
    func testReadAndLookUp() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-previewThread"]
        app.launch()
        tab("查词")
        XCTAssertTrue(app.buttons["open-daily"].waitForExistence(timeout:15))
        app.buttons["open-daily"].tap()
        let article = app.descendants(matching:.any)["daily-reading"].firstMatch
        if !article.waitForExistence(timeout:8), app.buttons["open-daily"].isHittable { app.buttons["open-daily"].tap() }
        XCTAssertTrue(article.waitForExistence(timeout:16))
        // Target the first word independently of the paragraph width and line count.
        let word = article.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:13,dy:11))
        if article.frame.minY > 470 { app.swipeUp(velocity:.slow) }
        XCTAssertTrue(article.wait(for: \.isHittable, toEqual: true, timeout: 10))
        capture("ShortRead")
        word.tap()
        XCTAssertTrue(app.buttons["lookup-selection"].waitForExistence(timeout:8))
        app.buttons["lookup-selection"].tap()
        let done = app.buttons["return-reading"]
        if !done.waitForExistence(timeout: 7), article.isHittable { word.tap() }
        XCTAssertTrue(done.waitForExistence(timeout:10))
        XCTAssertTrue(app.buttons["ask-word"].exists)
        capture("QuickLookup")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 10))
        XCTAssertTrue(article.wait(for: \.isHittable, toEqual: true, timeout: 10))
        word.press(forDuration:1.0)
        let selection = app.buttons["lookup-selection"]
        XCTAssertTrue(selection.waitForExistence(timeout:8))
        XCTAssertTrue(app.buttons["read-selection"].exists)
        XCTAssertTrue(app.buttons["clear-selection"].exists)
        capture("PressSelect")
        selection.tap()
        XCTAssertTrue(done.waitForExistence(timeout:12))
        done.tap()
        XCTAssertTrue(app.textViews["reading-term"].waitForExistence(timeout:6))
        let term = app.textViews["reading-term"]
        if !term.isHittable { app.swipeUp() }
        term.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:12,dy:9)).press(forDuration:1)
        let clear = app.buttons["clear-selection"].firstMatch
        XCTAssertTrue(clear.waitForExistence(timeout:5))
        if !clear.isHittable || clear.frame.maxY > app.windows.firstMatch.frame.height * 0.72 {
            app.swipeUp(velocity:.slow)
        }
        XCTAssertTrue(clear.wait(for:\.isHittable,toEqual:true,timeout:6))
        clear.tap()
        XCTAssertTrue(selection.waitForNonExistence(timeout:5))
        XCTAssertTrue(app.textViews["reading-pattern"].waitForExistence(timeout:5))
    }
}

extension QuattroUITests {
    func testDailySource() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-sampleNBA"]
        app.launch()
        tab("Search")
        let source = app.buttons["daily-source"].firstMatch
        XCTAssertTrue(source.wait(for:\.isHittable,toEqual:true,timeout:15))
        XCTAssertTrue(app.descendants(matching:.any)["source-action"].firstMatch.isHittable)
        app.buttons["rotate-daily"].firstMatch.tap()
        let back = app.buttons["daily-news-retry"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout:8))
        XCTAssertTrue(source.exists)
        back.tap()
        XCTAssertTrue(back.waitForNonExistence(timeout:8))
        let open = app.buttons["open-daily"].firstMatch
        if !open.isHittable { app.swipeUp(velocity:.slow) }
        XCTAssertTrue(open.wait(for:\.isHittable,toEqual:true,timeout:10))
        capture("DailySource")
        open.tap()
        if !app.buttons["study-language"].firstMatch.waitForExistence(timeout:6), open.isHittable { open.tap() }
        capture("OpenedDaily")
        let article = app.descendants(matching:.any)["daily-article"].firstMatch
        XCTAssertTrue(article.waitForExistence(timeout:15))
        XCTAssertTrue(app.descendants(matching:.any)["share-article"].firstMatch.exists)
        XCTAssertTrue(app.descendants(matching:.any)["explore-source"].firstMatch.exists)
        capture("DailyArticle")
    }

    func testBasketballBrief() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-sampleNBA"]
        app.launch()
        tab("Search")
        XCTAssertTrue(app.staticTexts["daily-publisher"].waitForExistence(timeout:15))
        XCTAssertTrue(app.buttons["daily-source"].firstMatch.waitForExistence(timeout:10))
        app.buttons["open-daily"].tap()
        XCTAssertTrue(app.buttons["brief-toggle"].waitForExistence(timeout:8))
        XCTAssertFalse(app.staticTexts["brief-translation-0"].exists)
        XCTAssertTrue(app.staticTexts["daily-title-gloss"].label.contains("your team"))
        XCTAssertTrue(app.textViews["reading-term-1"].exists && app.textViews["reading-pattern-1"].exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "observe")).firstMatch.exists)
        let tip = app.staticTexts["daily-usage-note"]
        XCTAssertTrue(tip.label.contains("tres partidos seguidos"))
        XCTAssertFalse(tip.label.contains("in a row"))
        capture("Basketball")
        app.buttons["brief-toggle"].tap()
        XCTAssertTrue(app.staticTexts["brief-translation-0"].waitForExistence(timeout:5))
        XCTAssertTrue(app.staticTexts["brief-translation-0"].label.contains("final quarter"))
        XCTAssertTrue(app.staticTexts["brief-translation-1"].label.contains("Fans"))
        capture("Bilingual")
        let toggle = app.buttons["brief-toggle"]
        for _ in 0..<2 {
            toggle.tap()
            XCTAssertFalse(app.staticTexts["brief-translation-0"].exists)
            toggle.tap()
            let line = app.descendants(matching:.any)["daily-reading"].firstMatch
            let gloss = app.staticTexts["brief-translation-0"]
            XCTAssertTrue(gloss.waitForExistence(timeout:4))
            XCTAssertLessThanOrEqual(line.frame.maxY,gloss.frame.minY + 1)
            XCTAssertLessThanOrEqual(gloss.frame.maxY,app.descendants(matching:.any)["daily-reading-1"].firstMatch.frame.minY + 1)
        }
        let menu = app.buttons["brief-language"]
        menu.tap()
        XCTAssertFalse(app.buttons["translate-es"].exists)
        app.buttons["translate-it"].tap()
        XCTAssertTrue(app.staticTexts["brief-translation-0"].waitForExistence(timeout:5))
        XCTAssertTrue(app.staticTexts["brief-translation-0"].label.contains("ultimo quarto"))
        XCTAssertTrue(app.staticTexts["daily-title-gloss"].label.contains("squadra"))
        XCTAssertTrue(tip.label.contains("tres partidos seguidos"))
        menu.tap()
        app.buttons["translate-en"].tap()
        app.buttons["brief-toggle"].tap()
        XCTAssertTrue(app.staticTexts["brief-translation-0"].waitForNonExistence(timeout:5))
        app.swipeUp(velocity:.slow)
        capture("FocusNotes")
        app.swipeUp(velocity:.slow)
        capture("SampleDialogue")
        app.buttons["ask-context"].tap()
        XCTAssertTrue(app.staticTexts["quoted-example"].waitForExistence(timeout:5))
        XCTAssertTrue(app.staticTexts["quoted-example"].label.contains("partidos seguidos"))
    }
}

extension QuattroUITests {
    func testCalendarStream() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults","-journalSample"]
        app.launch()
        openJournal()
        let today = Calendar.current.component(.day,from:Date())
        let latest = app.buttons["journal-day-\(today)"]
        XCTAssertTrue(latest.waitForExistence(timeout:8))
        XCTAssertTrue(latest.isSelected)
        let stream = app.scrollViews["journal-stream"]
        XCTAssertTrue(stream.waitForExistence(timeout:5))
        capture("Journal")
        let start = app.staticTexts["visible-day"].label
        let up = stream.coordinate(withNormalizedOffset:CGVector(dx:0.51,dy:0.69))
        let end = stream.coordinate(withNormalizedOffset:CGVector(dx:0.54,dy:0.08))
        let month = app.staticTexts["calendar-month"].label
        // Three items share today's date, so a short swipe can stay on today.
        for _ in 0..<4 where start == app.staticTexts["visible-day"].label {
            up.press(forDuration:0.10,thenDragTo:end,withVelocity:.slow,thenHoldForDuration:0.25)
        }
        capture("StreamDay")
        XCTAssertNotEqual(start,app.staticTexts["visible-day"].label)
        XCTAssertFalse(latest.isSelected)
        for _ in 0..<11 where app.staticTexts["calendar-month"].label == month {
            up.press(forDuration:0.10,thenDragTo:end,withVelocity:.slow,thenHoldForDuration:0.24)
        }
        capture("StreamMonth")
        XCTAssertNotEqual(app.staticTexts["calendar-month"].label,month)
        app.buttons["journal-latest"].tap()
        XCTAssertTrue(latest.wait(for:\.isSelected,toEqual:true,timeout:4))
        XCTAssertTrue(app.buttons["review-es:pan"].wait(for:\.isHittable,toEqual:true,timeout:4))
        let day = Calendar.current.date(byAdding:.day,value:-2,to:Date())!
        if Calendar.current.isDate(day,equalTo:Date(),toGranularity:.month) {
            app.buttons["journal-day-\(Calendar.current.component(.day,from:day))"].tap()
            XCTAssertTrue(app.buttons["review-zh:花园"].wait(for:\.isHittable,toEqual:true,timeout:5))
            XCTAssertTrue(app.buttons["journal-day-\(Calendar.current.component(.day,from:day))"].isSelected)
        }
    }

    func testFolderSave() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults"]
        app.launch()
        tab("查词")
        search("fork")
        app.buttons["加入词迹"].tap()
        XCTAssertTrue(app.buttons["choose-topic-tableware"].waitForExistence(timeout:6))
        XCTAssertTrue(app.buttons["choose-topic-tableware"].isSelected)
        XCTAssertTrue(app.buttons["choose-topic-objects"].isSelected)
        capture("SaveSheet")
        app.buttons["choose-topic-objects"].tap()
        app.buttons["new-folder"].tap()
        let field = app.alerts.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout:4))
        field.typeText("Kitchen")
        app.alerts.buttons["create-folder"].firstMatch.tap()
        let folder = app.buttons["Kitchen"]
        XCTAssertTrue(folder.waitForExistence(timeout:5))
        XCTAssertTrue(folder.isSelected)
        capture("NewFolder")
        app.buttons["save-topics"].tap()
        openJournal()
        showTopics()
        XCTAssertTrue(app.buttons["topic-tableware"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["topic-objects"].exists)
        capture("SavedFolders")
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        openJournal()
        showTopics()
        let custom = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'topic-folder-'")).firstMatch
        XCTAssertTrue(custom.waitForExistence(timeout:6))
        custom.tap()
        XCTAssertTrue(app.buttons["review-en:fork"].waitForExistence(timeout:5))
        app.buttons["编辑收藏"].firstMatch.tap()
        app.buttons["auto-topics"].tap()
        app.buttons["save-topics"].tap()
        XCTAssertTrue(app.buttons["review-en:fork"].waitForNonExistence(timeout:6))
    }
}

extension QuattroUITests {
    func testCategoryRemoval() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting","-resetTestDefaults"]
        app.launch()
        tab("查词")
        search("fork")
        app.buttons["加入词迹"].tap()
        app.buttons["new-folder"].tap()
        app.alerts.textFields.firstMatch.typeText("Kitchen")
        app.alerts.buttons["create-folder"].firstMatch.tap()
        app.buttons["save-topics"].tap()
        openJournal()
        showTopics()
        app.buttons["manage-topics"].tap()
        let folder = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'topic-folder-'")).firstMatch
        folder.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout:4))
        capture("DeleteFolder")
        app.alerts.buttons["cancel-category-deletion"].firstMatch.tap()
        XCTAssertTrue(folder.waitForExistence(timeout:4))
        folder.tap()
        app.alerts.buttons["confirm-category-deletion"].firstMatch.tap()
        XCTAssertTrue(folder.waitForNonExistence(timeout:4))
        app.buttons["topic-objects"].tap()
        app.alerts.buttons["confirm-category-deletion"].firstMatch.tap()
        XCTAssertTrue(app.buttons["topic-objects"].waitForNonExistence(timeout:4))
        app.terminate()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        openJournal()
        showTopics()
        XCTAssertTrue(app.buttons["topic-tableware"].waitForExistence(timeout:5))
        XCTAssertFalse(folder.exists || app.buttons["topic-objects"].exists)
        let menu = app.buttons["restore-topics"]
        let restore = app.buttons["restore-objects"]
        XCTAssertTrue(menu.wait(for: \.isHittable, toEqual: true, timeout: 5))
        menu.tap()
        if !restore.waitForExistence(timeout: 3) { menu.tap() }
        XCTAssertTrue(restore.wait(for: \.isHittable, toEqual: true, timeout: 5))
        restore.tap()
        XCTAssertTrue(app.buttons["topic-objects"].waitForExistence(timeout:4))
        app.buttons["by-date"].tap()
        XCTAssertTrue(app.buttons["review-en:fork"].waitForExistence(timeout:6))
    }
}
