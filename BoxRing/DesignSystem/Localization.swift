import Foundation

/// Typed localization accessors backed 1:1 by `BoxRing/Resources/Localizable.xcstrings`.
public enum L10n {
    private static func tr(_ key: String, fallback: String) -> String {
        NSLocalizedString(key, tableName: nil, bundle: .main, value: fallback, comment: "")
    }

    public static var startBout: String { tr("start_bout", fallback: "Start Round") }
    public static var rounds: String { tr("rounds", fallback: "Rounds") }
    public static var work: String { tr("work", fallback: "Work") }
    public static var rest: String { tr("rest", fallback: "Rest") }
    public static var redo: String { tr("redo", fallback: "Redo") }
    public static var skip: String { tr("skip", fallback: "Skip") }
    public static var settings: String { tr("settings", fallback: "Settings") }
    public static var perRoundPlan: String { tr("per_round_plan", fallback: "Custom Rounds") }
    public static var nextRound: String { tr("next_round", fallback: "NEXT") }
    public static var allComplete: String { tr("all_complete", fallback: "Session Complete") }

    public static var done: String { tr("done", fallback: "Done") }
    public static var save: String { tr("save", fallback: "Save") }
    public static var readyLabel: String { tr("ready_label", fallback: "Ready") }
    public static var getReadyBadge: String { tr("get_ready_badge", fallback: "GET READY") }
    public static var workBadge: String { tr("work_badge", fallback: "WORK") }
    public static var restBadge: String { tr("rest_badge", fallback: "REST") }
    public static var pausedBadge: String { tr("paused_badge", fallback: "PAUSED") }
    public static var infiniteLabel: String { tr("infinite_label", fallback: "Infinite") }
    public static var offLabel: String { tr("off_label", fallback: "Off") }

    public static var returnHome: String { tr("return_home", fallback: "Home") }
    public static var trainAgain: String { tr("train_again", fallback: "Again") }

    public static var selectRoundsTitle: String { tr("select_rounds_title", fallback: "Select Rounds") }
    public static var selectWorkTitle: String { tr("select_work_title", fallback: "Select Work Time") }
    public static var selectRestTitle: String { tr("select_rest_title", fallback: "Select Rest Time") }

    public static var prepBufferTitle: String { tr("prep_buffer_title", fallback: "Prep Buffer") }
    public static var alertVolumeTitle: String { tr("alert_volume_title", fallback: "Independent Alert Volume") }
    public static var previewBell: String { tr("preview_bell", fallback: "Test Bell") }
    public static var soundBell: String { tr("sound_bell", fallback: "Classic Bell") }
    public static var soundBuzzer: String { tr("sound_buzzer", fallback: "Arena Buzzer") }
    public static var soundClapper: String { tr("sound_clapper", fallback: "Wood Clapper") }

    public static var smartDuckingTitle: String { tr("smart_ducking_title", fallback: "Smart Music Ducking") }
    public static var smartDuckingSubtitle: String { tr("smart_ducking_subtitle", fallback: "Dips background music during cues and restores immediately") }
    public static var silentBypassTitle: String { tr("silent_bypass_title", fallback: "Bypass Silent Switch") }
    public static var silentBypassSubtitle: String { tr("silent_bypass_subtitle", fallback: "Play round bells even when hardware mute is on") }

    public static var finalWarningTitle: String { tr("final_warning_title", fallback: "Final Warning Cue") }
    public static var gloveModeTitle: String { tr("glove_mode_title", fallback: "Glove Mode") }
    public static var gloveModeSubtitle: String { tr("glove_mode_subtitle", fallback: "Tap timer card to pause · Hold Pause 0.8s to end & reset") }

    public static var perRoundHeaderTitle: String { tr("per_round_header_title", fallback: "Round Plan") }
    public static var perRoundEnabledSubtitleFormat: String { tr("per_round_enabled_subtitle", fallback: "Active · %d custom rounds & drills") }
    public static var perRoundUniformSubtitle: String { tr("per_round_uniform_subtitle", fallback: "Uniform mode · Tap to customize each round") }
    public static var perRoundSummaryFormat: String { tr("per_round_summary_format", fallback: "%d rounds · Custom work, rest & drills") }
    public static var totalDurationFormat: String { tr("total_duration_format", fallback: "Total %@") }
    public static var lastRoundNoRest: String { tr("last_round_no_rest", fallback: "No rest on final round") }
    public static var addRound: String { tr("add_round", fallback: "Add Round") }
    public static var customTagTitle: String { tr("custom_tag_title", fallback: "Edit Round Drill") }
    public static var customTagPlaceholder: String { tr("custom_tag_placeholder", fallback: "e.g. Heavy Bag, Footwork") }
    public static var cancel: String { tr("cancel", fallback: "Cancel") }
    public static var presetsSectionBuiltIn: String { tr("presets_section_builtin", fallback: "Presets") }

    public static func roundNumberLabel(_ number: Int) -> String {
        String(format: tr("round_number_format", fallback: "Round %d"), number)
    }

    public static func roundsOptionLabel(_ count: Int) -> String {
        String(format: tr("rounds_option_format", fallback: "%d Rounds"), count)
    }

    public static func finalWarningBadge(_ seconds: Int) -> String {
        String(format: tr("final_warning", fallback: "FINAL %ds"), seconds).uppercased()
    }

    public static func completeSummary(rounds: Int, totalFormatted: String) -> String {
        String(format: tr("complete_summary_format", fallback: "%d Rounds · Total %@"), rounds, totalFormatted)
    }

    public static func perRoundEnabledSubtitle(_ count: Int) -> String {
        String(format: perRoundEnabledSubtitleFormat, count)
    }

    public static func perRoundSummary(_ count: Int) -> String {
        String(format: perRoundSummaryFormat, count)
    }

    public static func totalDuration(_ formatted: String) -> String {
        String(format: totalDurationFormat, formatted)
    }
}
