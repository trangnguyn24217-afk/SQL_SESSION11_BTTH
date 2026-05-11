-- =============================================
-- Khởi tạo bảng mẫu
-- =============================================
CREATE TABLE IF NOT EXISTS Medicines (
    medicine_id INT PRIMARY KEY,
    name        VARCHAR(100),
    price       DECIMAL(10,2),
    stock       INT
);

CREATE TABLE IF NOT EXISTS Patient_Invoices (
    patient_id INT PRIMARY KEY,
    total_due  DECIMAL(15,2) DEFAULT 0
);

-- Dữ liệu test
INSERT INTO Medicines VALUES
    (1, 'Paracetamol', 5000.00, 100),
    (2, 'Amoxicillin', 15000.00, 8);

INSERT INTO Patient_Invoices VALUES
    (201, 0),
    (202, 50000),
    (203, 0);

-- =============================================
-- Stored Procedure: ProcessPrescription
-- =============================================
DELIMITER //

CREATE PROCEDURE ProcessPrescription(
    IN  p_patient_id    INT,
    IN  p_medicine_id   INT,
    IN  p_quantity      INT,
    IN  p_discount_code VARCHAR(20),
    OUT p_status_msg    VARCHAR(200)
)
BEGIN
    -- Khai báo biến cục bộ
    DECLARE v_stock       INT;
    DECLARE v_unit_price  DECIMAL(10,2);
    DECLARE v_total       DECIMAL(15,2);
    DECLARE v_final_price DECIMAL(15,2);

    -- Lấy thông tin thuốc từ kho
    SELECT stock, price
    INTO v_stock, v_unit_price
    FROM Medicines
    WHERE medicine_id = p_medicine_id;

    -- Ràng buộc: Kiểm tra tồn kho
    IF p_quantity > v_stock THEN
        SET p_status_msg = 'Thất bại: Kho không đủ thuốc.';

    ELSE
        -- Tính tiền (lưu vào biến cục bộ trước)
        SET v_total = p_quantity * v_unit_price;

        -- Áp dụng chính sách giảm giá
        IF p_discount_code = 'NV-RIKKEI' THEN
            SET v_final_price = v_total * 0.50;
        ELSE
            -- Mã rác hoặc NULL → tính giá gốc
            SET v_final_price = v_total;
        END IF;

        -- Trừ kho thuốc
        UPDATE Medicines
        SET stock = stock - p_quantity
        WHERE medicine_id = p_medicine_id;

        -- Cộng dồn vào tổng nợ bệnh nhân
        UPDATE Patient_Invoices
        SET total_due = total_due + v_final_price
        WHERE patient_id = p_patient_id;

        SET p_status_msg = 'Thành công: Đã xử lý đơn thuốc.';
    END IF;
END //

DELIMITER ;
-- Kịch bản 1: Kê đơn bình thường, không có mã giảm giá
-- medicine_id=1 (Paracetamol, 5000đ, stock=100), số lượng 10
CALL ProcessPrescription(201, 1, 10, NULL, @msg);
SELECT @msg AS ket_qua;
-- Kết quả: 'Thành công: Đã xử lý đơn thuốc.'
-- Patient 201 total_due += 50,000 | Medicines stock = 90

-- Kịch bản 2: Kê đơn có mã NV-RIKKEI (giảm 50%)
-- medicine_id=1 (5000đ), số lượng 4 → gốc 20,000 → sau giảm 10,000
CALL ProcessPrescription(202, 1, 4, 'NV-RIKKEI', @msg);
SELECT @msg AS ket_qua;
-- Kết quả: 'Thành công: Đã xử lý đơn thuốc.'
-- Patient 202 total_due += 10,000

-- Kịch bản 3: Bẫy vượt quá tồn kho
-- medicine_id=2 (Amoxicillin, stock=8), kê 10 viên
CALL ProcessPrescription(203, 2, 10, NULL, @msg);
SELECT @msg AS ket_qua;
-- Kết quả: 'Thất bại: Kho không đủ thuốc.'
-- Không có UPDATE nào được thực thi