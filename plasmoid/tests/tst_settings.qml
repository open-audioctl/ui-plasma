import QtQuick
import QtTest
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../contents/ui"

TestCase {
    id: testCase
    name: "ControlEditorTests"
    width: 560
    height: 520
    visible: true
    when: windowShown

    SignalSpy {
        id: valueSpy
        target: editor
        signalName: "valueSubmitted"
    }

    SignalSpy {
        id: actionSpy
        target: editor
        signalName: "actionTriggered"
    }

    SignalSpy {
        id: cancelSpy
        target: editor
        signalName: "cancelActionTriggered"
    }

    ControlEditor {
        id: editor
        x: 10
        y: 10
        width: 360
        control: null
    }

    function tenBands() {
        return [
            { id: "b31", shortLabel: "31", fullLabel: "31 Гц", value: 4 },
            { id: "b63", shortLabel: "63", fullLabel: "63 Гц", value: 4 },
            { id: "b125", shortLabel: "125", fullLabel: "125 Гц", value: -1 },
            { id: "b250", shortLabel: "250", fullLabel: "250 Гц", value: -1 },
            { id: "b500", shortLabel: "500", fullLabel: "500 Гц", value: 0 },
            { id: "b1k", shortLabel: "1k", fullLabel: "1 кГц", value: 0 },
            { id: "b2k", shortLabel: "2k", fullLabel: "2 кГц", value: 0 },
            { id: "b4k", shortLabel: "4k", fullLabel: "4 кГц", value: 0 },
            { id: "b8k", shortLabel: "8k", fullLabel: "8 кГц", value: 0 },
            { id: "b16k", shortLabel: "16k", fullLabel: "16 кГц", value: 0 }
        ];
    }

    function collectVisibleTexts(item, out) {
        if (!item || !item.visible) {
            return;
        }
        if (typeof item.text === "string" && item.text.length > 0) {
            out.push(item.text);
        }
        const kids = item.children || [];
        for (let i = 0; i < kids.length; ++i) {
            collectVisibleTexts(kids[i], out);
        }
    }

    function init() {
        valueSpy.clear();
        actionSpy.clear();
        cancelSpy.clear();
        editor.busy = false;
        editor.compactSegmented = false;
        editor.width = 360;
        editor.control = null;
        wait(0);
    }

    function test_binding_values_never_emits_change() {
        editor.control = {
            id: "voice_focus",
            kind: "toggle",
            label: "Фокус на голосе",
            writable: true,
            value: true
        };
        wait(0);
        compare(valueSpy.count, 0);

        editor.control = {
            id: "ambient_level",
            kind: "range",
            label: "Уровень прозрачности",
            writable: true,
            value: 15,
            min: 1,
            max: 20,
            step: 1
        };
        wait(0);
        compare(valueSpy.count, 0);

        editor.control = {
            id: "eq_preset",
            kind: "choice",
            label: "Пресет эквалайзера",
            writable: true,
            value: "custom",
            presentation: "dropdown",
            options: [
                { value: "off", label: "Выкл" },
                { value: "custom", label: "Пользовательский" }
            ]
        };
        wait(0);
        compare(valueSpy.count, 0);

        editor.control = {
            id: "eq_curve",
            kind: "curve",
            label: "Кривая эквалайзера",
            writable: true,
            revision: "rev-opaque-1",
            bands: tenBands(),
            min: -6,
            max: 6,
            step: 1,
            unit: "дБ",
            applyLabel: "Применить",
            cancelLabel: "Отмена"
        };
        wait(0);
        compare(valueSpy.count, 0);
        compare(actionSpy.count, 0);
    }

    function test_toggle_real_click_and_inline_layout() {
        editor.control = {
            id: "voice_focus",
            kind: "toggle",
            label: "Фокус на голосе",
            writable: true,
            value: false
        };
        waitForRendering(editor);

        const titleLabel = findChild(editor, "controlTitleLabel");
        const toggleControl = findChild(editor, "toggleControl");
        verify(titleLabel !== null && toggleControl !== null);
        verify(toggleControl.visible);
        compare(toggleControl.checked, false);

        const titlePos = titleLabel.mapToItem(editor, 0, titleLabel.height / 2);
        const togglePos = toggleControl.mapToItem(editor, 0, toggleControl.height / 2);
        verify(Math.abs(titlePos.y - togglePos.y) < 12);

        mouseClick(toggleControl);
        compare(valueSpy.count, 1);
        compare(valueSpy.signalArguments[0][0], "voice_focus");
        compare(valueSpy.signalArguments[0][1], true);

        // Stays on confirmed value until backend updates snapshot
        compare(toggleControl.checked, false);

        editor.control = Object.assign({}, editor.control, { value: true });
        wait(0);
        compare(toggleControl.checked, true);
        compare(valueSpy.count, 1);
    }

    function test_range_slider_release_and_keyboard_emit_once() {
        editor.control = {
            id: "mic_gain",
            kind: "range",
            label: "Усиление микрофона",
            writable: true,
            value: 18,
            min: 0,
            max: 36,
            step: 1,
            unit: "дБ"
        };
        waitForRendering(editor);

        const titleLabel = findChild(editor, "controlTitleLabel");
        const rangeValueLabel = findChild(editor, "rangeValueLabel");
        const rangeSlider = findChild(editor, "rangeSlider");
        verify(titleLabel !== null && rangeValueLabel !== null && rangeSlider !== null);
        compare(rangeValueLabel.text, "18 дБ");

        const titlePos = titleLabel.mapToItem(editor, 0, titleLabel.height / 2);
        const valuePos = rangeValueLabel.mapToItem(editor, 0, rangeValueLabel.height / 2);
        verify(Math.abs(titlePos.y - valuePos.y) < 12);

        // Drag emits nothing during motion, then emits once on release
        const midY = Math.round(rangeSlider.height / 2);
        mousePress(rangeSlider, Math.round(rangeSlider.width * 0.5), midY);
        mouseMove(rangeSlider, Math.round(rangeSlider.width * 0.72), midY);
        compare(valueSpy.count, 0);
        mouseMove(rangeSlider, Math.round(rangeSlider.width * 0.85), midY);
        compare(valueSpy.count, 0);
        mouseRelease(rangeSlider, Math.round(rangeSlider.width * 0.85), midY);

        compare(valueSpy.count, 1);
        compare(valueSpy.signalArguments[0][0], "mic_gain");
        verify(valueSpy.signalArguments[0][1] > 18);
        verify(valueSpy.signalArguments[0][1] <= 36);

        // Keyboard adjustment emits once on key release
        valueSpy.clear();
        rangeSlider.forceActiveFocus();
        keyClick(Qt.Key_Right);
        compare(valueSpy.count, 1);
        compare(valueSpy.signalArguments[0][0], "mic_gain");
        compare(valueSpy.signalArguments[0][1], 19);
    }

    function test_dropdown_choice_hints_confirm_and_no_overlap() {
        const hfpConfirm = {
            severity: "warning",
            text: "Включить микрофон гарнитуры? Качество воспроизведения снизится.",
            confirmLabel: "Переключить",
            cancelLabel: "Отмена"
        };
        editor.control = {
            id: "system.profile",
            kind: "choice",
            label: "Аудиопрофиль ПК",
            writable: true,
            value: "a2dp-hq",
            presentation: "dropdown",
            options: [
                { value: "a2dp-hq", label: "Музыка · Высокое качество", hint: "Битрейт до 990 кбит/с, только воспроизведение" },
                { value: "hfp-call", label: "Гарнитура · Звонки", hint: "Двусторонний звук для звонков и конференций", confirm: hfpConfirm }
            ]
        };
        waitForRendering(editor);

        const choiceButton = findChild(editor, "choiceButton");
        const choiceButtonLabel = findChild(editor, "choiceButtonLabel");
        const descriptionLabel = findChild(editor, "descriptionLabel");
        const choiceMenu = findChild(editor, "choiceMenu");

        compare(choiceButtonLabel.text, "Музыка · Высокое качество");
        compare(descriptionLabel.visible, true);
        verify(descriptionLabel.text.indexOf("990 кбит/с") !== -1);
        verify(descriptionLabel.y >= choiceButton.y + choiceButton.height);

        mouseClick(choiceButton);
        tryVerify(function () {
            return choiceMenu.opened;
        });

        for (let i = 0; i < choiceMenu.count; ++i) {
            const item = choiceMenu.itemAt(i);
            const lbl = findChild(item, "choiceMenuItemLabel_" + i);
            const hint = findChild(item, "choiceMenuItemHint_" + i);
            verify(lbl !== null && hint !== null && hint.visible);
            verify(lbl.height > 0 && hint.height > 0);
            verify(hint.y >= lbl.y + lbl.height);
            verify(item.height >= lbl.height + hint.height);
            if (i > 0) {
                const prev = choiceMenu.itemAt(i - 1);
                verify(item.y >= prev.y + prev.height - 1);
            }
        }

        mouseClick(choiceMenu.itemAt(1));
        tryVerify(function () {
            return !choiceMenu.visible;
        });
        compare(valueSpy.count, 1);
        compare(valueSpy.signalArguments[0][0], "system.profile");
        compare(valueSpy.signalArguments[0][1], "hfp-call");
        compare(valueSpy.signalArguments[0][2].confirmLabel, "Переключить");
        // Confirmed value stays displayed until snapshot updates
        compare(choiceButtonLabel.text, "Музыка · Высокое качество");
    }

    function test_segmented_choice_with_icons_symmetry_and_cjk_labels() {
        for (const w of [340, 392, 540]) {
            editor.width = w - 24;
            editor.control = {
                id: "mode",
                kind: "choice",
                label: "Режим работы",
                hint: "ANC подавляет внешний шум, «Прозрачность» пропускает окружающие звуки.",
                writable: true,
                value: "noise_cancel",
                presentation: "segmented",
                options: [
                    { value: "noise_cancel", label: "Шумоподавление", icon: "audio-volume-muted", hint: "Активное шумоподавление" },
                    { value: "transparent", label: "Прозрачность", icon: "audio-volume-medium" },
                    { value: "off", label: "Выкл.", icon: "audio-volume-low" }
                ]
            };
            waitForRendering(editor);

            const btns = ["noise_cancel", "transparent", "off"].map(function (v) {
                return findChild(editor, "choiceSegment_" + v);
            });
            verify(btns.every(function (b) { return b !== null; }));
            for (let i = 0; i < btns.length; ++i) {
                verify(Math.abs(btns[i].width - btns[0].width) <= 1);
                compare(btns[i].height, btns[0].height);
                if (i > 0) {
                    verify(btns[i].x >= btns[i - 1].x + btns[i - 1].width - 1);
                }
            }
        }

        // Inline description stays hidden under segmented mode buttons; hint lives on hover tooltips
        const desc = findChild(editor, "descriptionLabel");
        verify(desc !== null);
        compare(desc.visible, false);

        // Click active button -> no write; click second button -> single write
        const seg0 = findChild(editor, "choiceSegment_noise_cancel");
        const seg1 = findChild(editor, "choiceSegment_transparent");
        compare(seg0.PlasmaComponents3.ToolTip.text, "Активное шумоподавление");
        compare(seg1.PlasmaComponents3.ToolTip.text, "ANC подавляет внешний шум, «Прозрачность» пропускает окружающие звуки.");
        mouseClick(seg0);
        compare(valueSpy.count, 0);
        mouseClick(seg1);
        compare(valueSpy.count, 1);
        compare(valueSpy.signalArguments[0][0], "mode");
        compare(valueSpy.signalArguments[0][1], "transparent");
        verify(seg0.checked && !seg1.checked);

        // Long Russian + CJK labels at narrow width never truncate or overlap
        editor.width = 280;
        editor.control = {
            id: "prompt_lang",
            kind: "choice",
            label: "Язык голосовых уведомлений устройства",
            writable: true,
            value: "zh",
            presentation: "dropdown",
            options: [
                { value: "ko", label: "한국어 · Korean" },
                { value: "ja", label: "日本語 · Japanese" },
                { value: "zh", label: "中文 · Chinese" }
            ]
        };
        waitForRendering(editor);
        const btnLbl = findChild(editor, "choiceButtonLabel");
        compare(btnLbl.text, "中文 · Chinese");
        compare(btnLbl.truncated, false);
    }

    function test_curve_ten_bands_and_extra_sliders_submit_v1_curve_edit() {
        editor.width = 300;
        editor.control = {
            id: "eq_curve",
            kind: "curve",
            label: "Кривая эквалайзера",
            writable: true,
            revision: "slot-rev-42",
            bands: tenBands(),
            extraSliders: [
                { id: "bass_boost", label: "Усиление баса", value: 0, min: -10, max: 10, step: 1, unit: "дБ" }
            ],
            min: -6,
            max: 6,
            step: 1,
            unit: "дБ",
            applyLabel: "Применить",
            cancelLabel: "Отмена"
        };
        waitForRendering(editor);

        // All 10 vertical sliders fit inside editor.width without overlapping
        let prevX = -1;
        for (let i = 0; i < 10; ++i) {
            const slider = findChild(editor, "eqBandSlider_" + i);
            verify(slider !== null);
            compare(slider.orientation, Qt.Vertical);
            const pos = slider.mapToItem(editor, 0, 0);
            verify(pos.x > prevX);
            verify(pos.x + slider.width <= editor.width + 1);
            prevX = pos.x;
        }

        // Opaque revision token MUST NOT leak into visible UI text
        const texts = [];
        collectVisibleTexts(editor, texts);
        for (let j = 0; j < texts.length; ++j) {
            verify(texts[j].indexOf("slot-rev-42") === -1);
        }

        const cancelBtn = findChild(editor, "eqCancelButton");
        const applyBtn = findChild(editor, "eqApplyButton");
        const band0 = findChild(editor, "eqBandSlider_0");
        const extra = findChild(editor, "eqExtraSlider_bass_boost");
        verify(cancelBtn !== null && applyBtn !== null && band0 !== null && extra !== null);
        compare(cancelBtn.enabled, false);
        compare(applyBtn.enabled, false);

        band0.forceActiveFocus();
        keyClick(Qt.Key_Up);
        compare(valueSpy.count, 0);
        compare(cancelBtn.enabled, true);
        compare(applyBtn.enabled, true);

        mouseClick(cancelBtn);
        compare(valueSpy.count, 0);
        compare(band0.value, 4);
        compare(applyBtn.enabled, false);

        // Edit band 0 and extra slider, then Apply -> emits exact CurveEdit schema
        band0.forceActiveFocus();
        keyClick(Qt.Key_Up);
        extra.forceActiveFocus();
        keyClick(Qt.Key_Right);
        mouseClick(applyBtn);

        compare(valueSpy.count, 1);
        compare(valueSpy.signalArguments[0][0], "eq_curve");
        const payload = valueSpy.signalArguments[0][1];
        compare(payload.revision, "slot-rev-42");
        compare(payload.bands.length, 10);
        compare(payload.bands[0].id, "b31");
        compare(payload.bands[0].value, 5);
        compare(payload.extraSliders.length, 1);
        compare(payload.extraSliders[0].id, "bass_boost");
        compare(payload.extraSliders[0].value, 1);
    }

    function test_curve_readonly_keeps_disabled_reason_and_hides_actions() {
        editor.control = {
            id: "eq_curve",
            kind: "curve",
            label: "Кривая эквалайзера",
            writable: false,
            disabledReason: "Выберите пользовательский пресет для редактирования",
            revision: "rev-ro",
            bands: tenBands(),
            min: -6,
            max: 6,
            step: 1,
            unit: "дБ",
            applyLabel: "Применить",
            cancelLabel: "Отмена"
        };
        waitForRendering(editor);

        const reasonLabel = findChild(editor, "reasonLabel");
        const applyBtn = findChild(editor, "eqApplyButton");
        const cancelBtn = findChild(editor, "eqCancelButton");
        verify(reasonLabel !== null && reasonLabel.visible);
        compare(reasonLabel.text, "Выберите пользовательский пресет для редактирования");
        compare(applyBtn.visible, false);
        compare(cancelBtn.visible, false);
    }

    function test_text_monospace_https_link_and_unknown_kind_readonly() {
        editor.control = {
            id: "release_notes",
            kind: "text",
            label: "Версия ПО",
            writable: false,
            value: "1.4.2",
            monospace: true,
            url: "https://example.org/releases/1.4.2"
        };
        waitForRendering(editor);
        const valLbl = findChild(editor, "textValueLabel");
        const urlBtn = findChild(editor, "textUrlButton");
        compare(valLbl.text, "1.4.2");
        compare(valLbl.font.family, "monospace");
        verify(urlBtn !== null && urlBtn.visible);

        // Non-HTTPS URL MUST NOT be rendered as clickable link
        editor.control = {
            id: "unsafe_url",
            kind: "text",
            label: "Link",
            writable: false,
            value: "text",
            url: "javascript:alert(1)"
        };
        wait(0);
        compare(urlBtn.visible, false);

        // Unknown control kind MUST render read-only and non-writable
        editor.control = {
            id: "future_matrix",
            kind: "spatial_matrix_v2",
            label: "Future Matrix",
            writable: true,
            value: "4x4"
        };
        waitForRendering(editor);
        const unknownLbl = findChild(editor, "unknownControlLabel");
        verify(unknownLbl !== null && unknownLbl.visible);
        compare(unknownLbl.text, "4x4");
        compare(editor.isWritable, false);
        compare(valueSpy.count, 0);
        compare(actionSpy.count, 0);
    }

    function test_action_and_progress_controls_and_theme_switching() {
        // Multi-option action with local file option
        editor.control = {
            id: "install_pkg",
            kind: "action",
            label: "Установка пакета",
            writable: true,
            buttonLabel: "Установить",
            emphasis: "primary",
            options: [
                { value: "pkg-a", label: "Пакет A", hint: "Основной образ" },
                { value: "pkg-b", label: "Пакет B", hint: "Дополнительный образ", confirm: { severity: "warning", text: "Установить B?", confirmLabel: "Да", cancelLabel: "Нет" } }
            ],
            acceptsLocalFile: true
        };
        waitForRendering(editor);
        const combo = findChild(editor, "actionOptionCombo");
        const submitBtn = findChild(editor, "actionFileSubmitButton");
        verify(combo !== null && combo.visible);
        verify(submitBtn !== null && submitBtn.visible);

        combo.activated(1);
        editor.selectedLocalFile = "/tmp/package.bin";
        mouseClick(submitBtn);
        compare(actionSpy.count, 1);
        compare(actionSpy.signalArguments[0][0], "install_pkg");
        compare(actionSpy.signalArguments[0][1].option, "pkg-b");
        compare(actionSpy.signalArguments[0][1].localFile, "/tmp/package.bin");
        compare(actionSpy.signalArguments[0][2].text, "Установить B?");

        // Progress control with cancel action
        editor.control = {
            id: "op_progress",
            kind: "progress",
            label: "Обновление",
            writable: false,
            state: "running",
            stageTitle: "Этап 1 из 2",
            stepText: "Передача данных…",
            percent: 45,
            detail: "Не отключайте устройство.",
            cancellable: true,
            cancelActionId: "cancel_op",
            cancelLabel: "Отменить"
        };
        waitForRendering(editor);
        const cancelBtn = findChild(editor, "progressCancelButton");
        verify(cancelBtn !== null && cancelBtn.visible);
        mouseClick(cancelBtn);
        compare(cancelSpy.count, 1);
        compare(cancelSpy.signalArguments[0][0], "cancel_op");

        // Verify dark & light theme color sets render cleanly without binding loops
        Kirigami.Theme.colorSet = Kirigami.Theme.Window;
        waitForRendering(editor);
        Kirigami.Theme.colorSet = Kirigami.Theme.View;
        waitForRendering(editor);
    }

    function test_curve_preserves_dirty_draft_on_same_revision_and_resets_on_new_revision() {
        const makeCurve = function (rev, band0Val, extraVal) {
            const bands = tenBands();
            bands[0].value = band0Val;
            return {
                id: "eq_curve",
                kind: "curve",
                label: "Кривая эквалайзера",
                writable: true,
                revision: rev,
                bands: bands,
                extraSliders: [
                    { id: "bass_boost", label: "Усиление баса", value: extraVal, min: -10, max: 10, step: 1, unit: "дБ" }
                ],
                min: -6,
                max: 6,
                step: 1,
                unit: "дБ",
                applyLabel: "Применить",
                cancelLabel: "Отмена"
            };
        };

        editor.control = makeCurve("rev-1", 4, 0);
        waitForRendering(editor);

        const band0 = findChild(editor, "eqBandSlider_0");
        const extra = findChild(editor, "eqExtraSlider_bass_boost");
        band0.forceActiveFocus();
        keyClick(Qt.Key_Up);
        extra.forceActiveFocus();
        keyClick(Qt.Key_Right);
        compare(editor.curveDirty, true);
        compare(editor.pendingBands[0].value, 5);
        compare(editor.pendingExtraSliders[0].value, 1);

        // Background OverviewChanged with identical id + revision MUST preserve dirty draft
        editor.control = makeCurve("rev-1", 4, 0);
        wait(0);
        compare(editor.curveDirty, true);
        compare(editor.pendingBands[0].value, 5);
        compare(editor.pendingExtraSliders[0].value, 1);

        // New revision MUST overwrite draft with fresh server state
        editor.control = makeCurve("rev-2", -2, 3);
        wait(0);
        compare(editor.curveDirty, false);
        compare(editor.pendingBands[0].value, -2);
        compare(editor.pendingExtraSliders[0].value, 3);
    }

    function test_long_local_filename_elides_without_pushing_submit_offscreen() {
        editor.width = 300;
        editor.control = {
            id: "install_fw",
            kind: "action",
            label: "Локальная прошивка",
            writable: true,
            buttonLabel: "Установить",
            emphasis: "primary",
            acceptsLocalFile: true
        };
        editor.selectedLocalFile = "/tmp/GenericAudioDeviceFirmwareUpdater_0A610A63_v1.6.0_r1_release_package.bin";
        waitForRendering(editor);

        const fileBtn = findChild(editor, "actionFileButton");
        const fileLbl = findChild(editor, "actionFileButtonLabel");
        const submitBtn = findChild(editor, "actionFileSubmitButton");
        verify(fileBtn !== null && fileLbl !== null && submitBtn !== null);
        compare(fileLbl.elide, Text.ElideMiddle);

        const submitPos = submitBtn.mapToItem(editor, 0, 0);
        verify(submitPos.x + submitBtn.width <= editor.width + 1);
        verify(submitBtn.width > 0);
    }
}
