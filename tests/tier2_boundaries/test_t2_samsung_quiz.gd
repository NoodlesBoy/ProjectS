extends TestBase

const LEVEL_UP_SCENE: PackedScene = preload("res://ui/hud/level_up_modal.tscn")


func test_samsung_quiz_catalog_has_valid_vietnamese_questions() -> void:
	var qs: Array[QuizQuestionData] = SamsungQuizCatalog.get_all_questions()
	assert_gte(qs.size(), 15, "Quiz bank must have at least 15 Samsung trivia questions")
	var ids: Dictionary = {}
	for q: QuizQuestionData in qs:
		assert_false(q.id.is_empty())
		assert_false(ids.has(q.id), "Duplicate quiz question id: %s" % q.id)
		ids[q.id] = true
		assert_false(q.question.is_empty())
		assert_eq(q.options.size(), 4, "Each question must have 4 options: %s" % q.id)
		assert_gte(q.correct_index, 0)
		assert_lt(q.correct_index, 4)
		assert_false(q.explanation.is_empty())


func test_quiz_correct_answer_unlocks_upgrade_selection() -> void:
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await get_tree().process_frame

	# Trigger level up
	s1.call("_on_xp_collected", 80)
	await get_tree().process_frame

	var modal: CanvasLayer = s1.get("_level_up_modal") as CanvasLayer
	assert_true(modal.visible, "LevelUpModal must open on level-up")
	assert_true(bool(modal.call("is_in_quiz_phase")), "Must show Samsung trivia quiz before upgrades")
	assert_true(get_tree().paused, "Game must pause during Samsung quiz")

	# Answer correctly
	var q: QuizQuestionData = modal.get("_current_question") as QuizQuestionData
	assert_not_null(q)
	modal.call("answer_quiz", q.correct_index)
	assert_eq(s1.run_state.quiz_total_count, 1)
	assert_eq(s1.run_state.quiz_correct_count, 1)

	# Continue to upgrade cards
	modal.call("_on_quiz_continue_pressed")
	assert_false(bool(modal.call("is_in_quiz_phase")), "Correct answer transitions to upgrade cards")
	assert_true(modal.visible, "Modal stays visible for upgrade selection")
	assert_true((modal.get_node("%UpgradeView") as Control).visible)


func test_quiz_wrong_answer_skips_upgrade_and_resumes() -> void:
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await get_tree().process_frame

	var upgrades_before: int = s1.run_state.run_upgrade_levels.size()
	s1.call("_on_xp_collected", 80)
	await get_tree().process_frame

	var modal: CanvasLayer = s1.get("_level_up_modal") as CanvasLayer
	var q: QuizQuestionData = modal.get("_current_question") as QuizQuestionData
	var wrong_idx: int = (q.correct_index + 1) % 4
	modal.call("answer_quiz", wrong_idx)
	assert_eq(s1.run_state.quiz_total_count, 1)
	assert_eq(s1.run_state.quiz_correct_count, 0)

	modal.call("_on_quiz_continue_pressed")
	assert_false(modal.visible, "Wrong answer closes modal without upgrade choice")
	assert_false(get_tree().paused, "Game resumes after skipping upgrade")
	assert_eq(s1.run_state.run_upgrade_levels.size(), upgrades_before, "No upgrade granted on wrong answer")


func test_quiz_auto_advances_on_correct_without_button() -> void:
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await get_tree().process_frame

	s1.call("_on_xp_collected", 80)
	await get_tree().process_frame
	var modal: CanvasLayer = s1.get("_level_up_modal") as CanvasLayer
	var q1: QuizQuestionData = modal.get("_current_question") as QuizQuestionData
	modal.call("answer_quiz", q1.correct_index)
	modal.call("_process", 1.2)
	assert_false(bool(modal.call("is_in_quiz_phase")), "Auto-transitions out of quiz on correct answer")
	assert_true((modal.get_node("%UpgradeView") as Control).visible, "Upgrade menu opens automatically on correct answer")


func test_quiz_auto_closes_on_wrong_without_button() -> void:
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await get_tree().process_frame

	s1.call("_on_xp_collected", 80)
	await get_tree().process_frame
	var modal: CanvasLayer = s1.get("_level_up_modal") as CanvasLayer
	var q2: QuizQuestionData = modal.get("_current_question") as QuizQuestionData
	modal.call("answer_quiz", (q2.correct_index + 1) % 4)
	modal.call("_process", 1.3)
	assert_false(modal.visible, "Modal closes automatically on wrong answer")
	assert_false(get_tree().paused, "Game resumes automatically on wrong answer")
