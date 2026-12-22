class_name SamsungQuizCatalog
extends RefCounted

## Curated Vietnamese trivia bank about Samsung & Galaxy ecosystem for level-up gamification.

static var _questions: Array[QuizQuestionData] = []


static func _ensure_loaded() -> void:
	if not _questions.is_empty():
		return
	_questions = [
		_q("q_01", "Galaxy S", "Công nghệ màn hình nổi bật gắn liền với Galaxy S đời đầu (S1) là gì?",
			["Super AMOLED", "Mini-LED", "E-Ink", "Plasma HD"], 0,
			"Galaxy S (2010) nổi tiếng với màn hình Super AMOLED rực rỡ và độ tương phản cao."),
		_q("q_02", "Galaxy S", "Tính năng S-Beam lần đầu xuất hiện rộng rãi trên dòng Galaxy S nào?",
			["Galaxy S1", "Galaxy S3", "Galaxy S6", "Galaxy S10"], 1,
			"Galaxy S3 giới thiệu S-Beam kết hợp NFC và Wi-Fi Direct để chạm chia sẻ nhanh."),
		_q("q_03", "Galaxy S", "Dòng Galaxy S đầu tiên đạt chuẩn kháng nước, kháng bụi IP67 là mẫu nào?",
			["Galaxy S2", "Galaxy S4", "Galaxy S5", "Galaxy S8"], 2,
			"Galaxy S5 (2014) là mẫu Galaxy S đầu tiên trang bị chuẩn kháng nước bụi IP67."),
		_q("q_04", "Galaxy S", "Khái niệm 'Màn hình vô cực' (Infinity Display) ra mắt trên thế hệ Galaxy S nào?",
			["Galaxy S6", "Galaxy S7", "Galaxy S8", "Galaxy S9"], 2,
			"Galaxy S8 giới thiệu Infinity Display viền siêu mỏng, loại bỏ nút Home vật lý."),
		_q("q_05", "Galaxy S", "Tính năng Wireless PowerShare (sạc ngược không dây) xuất hiện từ dòng Galaxy S nào?",
			["Galaxy S8", "Galaxy S9", "Galaxy S10", "Galaxy S21"], 2,
			"Galaxy S10 ra mắt Wireless PowerShare, cho phép sạc ngược cho tai nghe và điện thoại khác."),
		_q("q_06", "Galaxy S", "Tần số quét màn hình 120Hz lần đầu có mặt trên thế hệ Galaxy S nào?",
			["Galaxy S9", "Galaxy S10", "Galaxy S20", "Galaxy S22"], 2,
			"Dòng Galaxy S20 (2020) là thế hệ Galaxy S đầu tiên hỗ trợ tần số quét 120Hz siêu mượt."),
		_q("q_07", "Galaxy S", "Dòng Galaxy S đầu tiên hỗ trợ bút S-Pen là thế hệ nào?",
			["Galaxy S10", "Galaxy S20", "Galaxy S21 Ultra", "Galaxy S23"], 2,
			"Galaxy S21 Ultra là mẫu Galaxy S đầu tiên hỗ trợ bút S-Pen (trước khi S22 Ultra tích hợp sẵn vào thân máy)."),
		_q("q_08", "Galaxy S", "Cảm biến camera 200MP và danh hiệu 'Mắt thần bóng đêm' nâng tầm nổi bật ở thế hệ nào?",
			["Galaxy S21", "Galaxy S22", "Galaxy S23 Ultra", "Galaxy S20"], 2,
			"Galaxy S23 Ultra trang bị cảm biến 200MP thế hệ mới cùng khả năng chụp đêm Nightography ấn tượng."),
		_q("q_09", "Galaxy AI", "Thế hệ Galaxy S nào mở đầu 'Kỷ nguyên Galaxy AI' với Khoanh tròn để tìm kiếm và Phiên dịch trực tiếp?",
			["Galaxy S22", "Galaxy S23", "Galaxy S24", "Galaxy S21"], 2,
			"Dòng Galaxy S24 (2024) chính thức mở ra kỷ nguyên Galaxy AI tích hợp sâu vào hệ thống."),
		_q("q_10", "Lịch sử Samsung", "Tên gọi 'Samsung' trong tiếng Hàn có nghĩa là gì?",
			["Ngôi sao xanh", "Ba ngôi sao", "Mặt trời mới", "Bảy đỉnh núi"], 1,
			"Samsung (삼성) có nghĩa là 'Ba ngôi sao' — biểu trưng cho sự lớn mạnh, đông đảo và bền vững."),
		_q("q_11", "Lịch sử Samsung", "Tập đoàn Samsung được thành lập vào năm nào tại Hàn Quốc?",
			["1938", "1958", "1969", "1982"], 0,
			"Samsung được cố Chủ tịch Lee Byung-chul sáng lập năm 1938 tại Daegu, Hàn Quốc."),
		_q("q_12", "Hệ sinh thái", "Giao diện người dùng hiện nay trên smartphone và tablet Samsung Galaxy có tên là gì?",
			["TouchWiz", "One UI", "Galaxy OS", "Bada UI"], 1,
			"One UI là giao diện hiện đại của Samsung, tối ưu thao tác một tay và đồng bộ hệ sinh thái."),
		_q("q_13", "Bảo mật", "Nền tảng bảo mật cấp độ phần cứng dành cho thiết bị Samsung Galaxy tên là gì?",
			["Samsung Shield", "Samsung Knox", "Galaxy Guard", "SafeCore"], 1,
			"Samsung Knox là nền tảng bảo mật đa lớp từ cấp độ chip đến phần mềm của Samsung."),
		_q("q_14", "Hệ sinh thái", "Tính năng nào giúp biến điện thoại Galaxy thành môi trường làm việc giống máy tính để bàn?",
			["Samsung DeX", "Samsung Cast", "Smart Switch", "Quick Share"], 0,
			"Samsung DeX mang lại trải nghiệm desktop đa cửa sổ khi kết nối màn hình ngoài hoặc PC."),
		_q("q_15", "Việt Nam & R&D", "Trung tâm Nghiên cứu và Phát triển Samsung Việt Nam (SRV) tại Hà Nội khánh thành vào năm nào?",
			["2018", "2020", "2022", "2024"], 2,
			"Trung tâm R&D Samsung Việt Nam (SRV) tại Tây Hồ Tây, Hà Nội khánh thành tháng 12/2022."),
		_q("q_16", "Hệ sinh thái", "Dòng điện thoại màn hình gập dọc nhỏ gọn của Samsung có tên gọi là gì?",
			["Galaxy Z Fold", "Galaxy Z Flip", "Galaxy Note", "Galaxy Tab"], 1,
			"Galaxy Z Flip là dòng smartphone gập vỏ sò nhỏ gọn, trong khi Z Fold gập ngang dạng sách."),
		_q("q_17", "Hệ sinh thái", "Ứng dụng điều khiển nhà thông minh và thiết bị IoT của Samsung có tên là gì?",
			["SmartThings", "Galaxy Home", "Samsung Link", "OneHome"], 0,
			"SmartThings kết nối và tự động hóa TV, tủ lạnh, máy lạnh, đèn và thiết bị Galaxy."),
		_q("q_18", "Công nghệ", "Tính năng 'Circle to Search' (Khoanh tròn để tìm kiếm) trên Galaxy AI giúp người dùng làm gì?",
			["Tăng tốc sạc pin", "Khoanh vùng vật thể trên màn hình để tìm kiếm ngay", "Chỉnh sửa mã nguồn", "Khóa ứng dụng"], 1,
			"Chỉ cần nhấn giữ thanh điều hướng và khoanh tròn bất kỳ nội dung nào để tra cứu tức thì."),
		_q("q_19", "Galaxy S", "Tính năng 'Khẩu độ kép' (Dual Aperture) lần đầu xuất hiện trên mẫu Galaxy S nào?",
			["Galaxy S7", "Galaxy S8", "Galaxy S9", "Galaxy S20"], 2,
			"Galaxy S9 sở hữu camera khẩu độ kép vật lý f/1.5 và f/2.4 tự điều chỉnh theo ánh sáng."),
		_q("q_20", "Hệ sinh thái", "Công cụ nào của Samsung giúp chuyển dữ liệu từ điện thoại cũ sang Samsung Galaxy nhanh chóng?",
			["Smart Switch", "Samsung Pass", "Good Lock", "Bixby Vision"], 0,
			"Smart Switch hỗ trợ chuyển danh bạ, ảnh, ứng dụng và cài đặt sang thiết bị Galaxy mới."),
		_q("q_21", "Galaxy S", "Galaxy S24 Ultra là mẫu Galaxy S đầu tiên sử dụng khung viền bằng chất liệu cao cấp nào?",
			["Titanium", "Nhôm tái chế", "Thép không gỉ", "Gốm Ceramic"], 0,
			"Galaxy S24 Ultra (2024) lần đầu trang bị khung viền Titanium siêu bền và nhẹ hơn."),
		_q("q_22", "Hệ sinh thái", "Thiết bị đeo thông minh dạng nhẫn theo dõi sức khỏe của Samsung có tên là gì?",
			["Galaxy Band", "Galaxy Ring", "Galaxy Loop", "Galaxy Fit"], 1,
			"Galaxy Ring là nhẫn thông minh tích hợp cảm biến theo dõi giấc ngủ, nhịp tim và Galaxy AI."),
		_q("q_23", "Phần cứng", "Dòng vi xử lý (SoC) di động do chính Samsung thiết kế và phát triển có tên là gì?",
			["Snapdragon", "Exynos", "Dimensity", "Kirin"], 1,
			"Exynos là dòng chip di động do Samsung LSI phát triển cho nhiều thiết bị Galaxy."),
		_q("q_24", "Hệ sinh thái", "Ứng dụng chính thức của Samsung cho phép tùy biến sâu giao diện One UI là gì?",
			["Good Lock", "Smart Switch", "Galaxy Store", "Samsung Flow"], 0,
			"Good Lock cung cấp hàng loạt module giúp cá nhân hóa màn hình khóa, đa nhiệm và cử chỉ."),
		_q("q_25", "Hệ sinh thái", "Tính năng chia sẻ tệp tốc độ cao không dây giữa các thiết bị Galaxy và PC Windows tên là gì?",
			["AirDrop", "Quick Share", "Nearby Cast", "Galaxy Sync"], 1,
			"Quick Share cho phép gửi ảnh, video và tài liệu dung lượng lớn cực nhanh qua Wi-Fi Direct."),
		_q("q_26", "Galaxy S", "Dòng Galaxy S đầu tiên có màn hình cong tràn hai cạnh (Dual-Edge) là mẫu nào?",
			["Galaxy S5", "Galaxy S6 edge", "Galaxy S7", "Galaxy S8"], 1,
			"Galaxy S6 edge (2015) gây ấn tượng mạnh với thiết kế màn hình cong tràn hai cạnh tiên phong."),
		_q("q_27", "Lịch sử Samsung", "Samsung Electronics — công ty điện tử chủ lực của tập đoàn Samsung — được thành lập vào năm nào?",
			["1938", "1955", "1969", "1988"], 2,
			"Samsung Electronics được thành lập năm 1969 tại Suwon, Hàn Quốc."),
		_q("q_28", "Hệ sinh thái", "Dòng tai nghe không dây true wireless của Samsung Galaxy mang tên gọi nào?",
			["Galaxy Pods", "Galaxy Buds", "Galaxy Sound", "Galaxy Air"], 1,
			"Galaxy Buds là dòng tai nghe không dây nổi tiếng của Samsung với chống ồn chủ động ANC."),
		_q("q_29", "Công nghệ", "Công nghệ lấy nét tự động siêu nhanh dùng toàn bộ điểm ảnh trên camera từ Galaxy S7 gọi là gì?",
			["Laser Focus", "Dual Pixel", "Phase Zoom", "Macro Shift"], 1,
			"Công nghệ Dual Pixel giúp mọi điểm ảnh đều tham gia lấy nét theo pha cực nhanh trong thiếu sáng."),
		_q("q_30", "Hệ sinh thái", "Dòng thiết bị gia dụng thông minh tùy biến màu sắc và tích hợp AI của Samsung mang tên gì?",
			["Bespoke", "EcoHome", "NeoLiving", "SmartLine"], 0,
			"Samsung Bespoke kết hợp thiết kế mô-đun đa sắc màu với công nghệ AI tiết kiệm năng lượng.")
	]


static func _q(
	p_id: String,
	p_topic: String,
	p_question: String,
	p_options: Array[String],
	p_correct: int,
	p_explanation: String
) -> QuizQuestionData:
	var q := QuizQuestionData.new()
	q.id = p_id
	q.topic = p_topic
	q.question = p_question
	q.options = PackedStringArray(p_options)
	q.correct_index = p_correct
	q.explanation = p_explanation
	return q


static func get_all_questions() -> Array[QuizQuestionData]:
	_ensure_loaded()
	return _questions


static func pick_question(rng: RandomNumberGenerator, asked_ids: Array[String]) -> QuizQuestionData:
	_ensure_loaded()
	var pool: Array[QuizQuestionData] = []
	for q: QuizQuestionData in _questions:
		if not asked_ids.has(q.id):
			pool.append(q)
	if pool.is_empty():
		asked_ids.clear()
		pool = _questions.duplicate()
	var chosen: QuizQuestionData = pool[rng.randi_range(0, pool.size() - 1)]
	asked_ids.append(chosen.id)
	return chosen
