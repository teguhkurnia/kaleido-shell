import QtQuick

// ============================================================================
// ShotI18n — built-in English / Ukrainian strings (English is the default).
// Override with `ShotStudio { i18n.language: "uk" }`.
// ============================================================================
QtObject {
    id: root

    property string language: "en"

    readonly property var _en: ({
        "shot.mode_region": "Region",
        "shot.mode_window": "Window",
        "shot.mode_screen": "Screen",
        "shot.mode_picker": "Picker",
        "shot.mode_qr": "QR",
        "shot.tool_arrow": "Arrow",
        "shot.tool_rect": "Rectangle",
        "shot.tool_brush": "Brush",
        "shot.tool_highlight": "Highlighter",
        "shot.tool_text": "Text",
        "shot.tool_blur": "Blur",
        "shot.tool_pixelate": "Pixelate",
        "shot.action_copy": "Copy",
        "shot.action_save": "Save",
        "shot.action_pin": "Pin",
        "shot.action_ocr": "OCR",
        "shot.action_open_folder": "Open folder",
        "shot.qr_open": "Open",
        "shot.qr_not_found": "No QR code found",
        "shot.qr_copied": "QR code copied",
        "shot.toast_copied": "Copied",
        "shot.toast_saved": "Saved",
        "shot.toast_copied_saved": "Copied & Saved",
        "shot.toast_pinned": "Pinned on screen",
        "shot.toast_color_copied": "Color copied",
        "shot.toast_error_copy": "Copy error",
        "shot.toast_error_save": "Save error",
        "shot.toast_ocr_copied": "OCR text copied",
        "shot.toast_ocr_empty": "No text detected",
        "shot.toast_ocr_error": "OCR failed",
        "shot.toast_ocr_unavailable": "OCR unavailable — install tesseract",
        "shot.pin_layer_top": "Always on top",
        "shot.pin_layer_bottom": "On desktop",
        "shot.pin_close": "Close",
        "shot.pin_close_all": "Close all pins",
        "shot.error_binary": "qsua-shot backend not found",
        "shot.error_capture": "Screenshot capture failed"
    })

    readonly property var _uk: ({
        "shot.mode_region": "Область",
        "shot.mode_window": "Вікно",
        "shot.mode_screen": "Екран",
        "shot.mode_picker": "Піпетка",
        "shot.mode_qr": "QR",
        "shot.tool_arrow": "Стрілка",
        "shot.tool_rect": "Прямокутник",
        "shot.tool_brush": "Пензлик",
        "shot.tool_highlight": "Маркер",
        "shot.tool_text": "Текст",
        "shot.tool_blur": "Розмиття",
        "shot.tool_pixelate": "Пікселізація",
        "shot.action_copy": "Копіювати",
        "shot.action_save": "Зберегти",
        "shot.action_pin": "Закріпити",
        "shot.action_ocr": "OCR",
        "shot.action_open_folder": "Відкрити папку",
        "shot.qr_open": "Відкрити",
        "shot.qr_not_found": "QR-код не знайдено",
        "shot.qr_copied": "QR-код скопійовано",
        "shot.toast_copied": "Скопійовано",
        "shot.toast_saved": "Збережено",
        "shot.toast_copied_saved": "Скопійовано і збережено",
        "shot.toast_pinned": "Закріплено на екрані",
        "shot.toast_color_copied": "Колір скопійовано",
        "shot.toast_error_copy": "Помилка копіювання",
        "shot.toast_error_save": "Помилка збереження",
        "shot.toast_ocr_copied": "Текст OCR скопійовано",
        "shot.toast_ocr_empty": "Текст не знайдено",
        "shot.toast_ocr_error": "Помилка OCR",
        "shot.toast_ocr_unavailable": "OCR недоступний — встановіть tesseract",
        "shot.pin_layer_top": "Поверх вікон",
        "shot.pin_layer_bottom": "На робочому столі",
        "shot.pin_close": "Закрити",
        "shot.pin_close_all": "Закрити всі піни",
        "shot.error_binary": "Бекенд qsua-shot не знайдено",
        "shot.error_capture": "Не вдалося зробити знімок екрана"
    })

    function t(key, params) {
        var lang = String(root.language || "en").toLowerCase()
        var dict = (lang === "uk" || lang === "ua" || lang === "uk-ua") ? root._uk : root._en
        var value = dict[key]
        if (value === undefined)
            value = root._en[key]
        if (value === undefined)
            return String(key)
        if (params && typeof params === "object") {
            for (var name in params) {
                if (Object.prototype.hasOwnProperty.call(params, name))
                    value = value.replace(new RegExp("\\{" + name + "\\}", "g"), String(params[name]))
            }
        }
        return String(value)
    }

    function setLanguage(lang) {
        var next = String(lang || "en").toLowerCase()
        root.language = (next === "uk" || next === "ua" || next === "uk-ua") ? "uk" : "en"
    }
}
