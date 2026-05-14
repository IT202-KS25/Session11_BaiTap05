-- Bước 1 — Kiểm tra khoa tồn tại
-- Chặn trường hợp: Dept_ID không tồn tại

-- Bước 2 — Kiểm tra bệnh nhân đã xuất viện
-- Nếu hồ sơ: status = 'Completed'--> Hủy giao dịch ngay.

-- Bước 3 — Kiểm tra còn giường trống 
-- Nếu không còn giường: Không được giải phóng giường cũ và không cập nhật bất kỳ dữ liệu nào



-- Procedure phụ — Tìm giường trống
DELIMITER //
CREATE PROCEDURE FindAvailableBed(
    IN p_dept_id INT,
    OUT p_bed_id INT
)
BEGIN

    SELECT bed_id
    INTO p_bed_id
    FROM Beds
    WHERE dept_id = p_dept_id AND patient_id IS NULL
    LIMIT 1;

END //

DELIMITER ;

DELIMITER //
CREATE PROCEDURE TransferPatientBed(
    IN p_patient_id INT,
    IN p_new_dept_id INT,
    OUT p_new_bed_id INT,
    OUT p_message VARCHAR(200)
)
BEGIN

    DECLARE v_current_bed_id INT;
    DECLARE v_dept_name VARCHAR(100);
    DECLARE v_completed_appointment INT DEFAULT 0;

    -- Mặc định
    SET p_new_bed_id = NULL;

    -- Kiểm tra khoa tồn tại
    SELECT dept_name
    INTO v_dept_name
    FROM Departments
    WHERE dept_id = p_new_dept_id;

    IF v_dept_name IS NULL THEN
        SET p_message = 'Từ chối: Khoa không tồn tại';

    ELSE
        -- Kiểm tra bệnh nhân đã xuất viện chưa
        SELECT COUNT(*)
        INTO v_completed_appointment
        FROM Appointments
        WHERE patient_id = p_patient_id AND status = 'Completed';

        IF v_completed_appointment > 0 THEN
            SET p_message = 'Từ chối: Bệnh nhân đã xuất viện';

        ELSE

            -- Gọi procedure phụ để tìm giường trống
            CALL FindAvailableBed(
                p_new_dept_id,
                p_new_bed_id
            );

            -- Không còn giường
            IF p_new_bed_id IS NULL THEN
                SET p_message =
                    CONCAT('Từ chối: Khoa ',v_dept_name,' đã hết giường');

            ELSE

                START TRANSACTION;

                -- Lấy giường hiện tại
                SELECT bed_id
                INTO v_current_bed_id
                FROM Beds
                WHERE patient_id = p_patient_id;

                -- Giải phóng giường cũ
                UPDATE Beds
                SET patient_id = NULL
                WHERE bed_id = v_current_bed_id;

                -- Gán vào giường mới
                UPDATE Beds
                SET patient_id = p_patient_id
                WHERE bed_id = p_new_bed_id;

                COMMIT;

                SET p_message =
                    CONCAT(
                        'Chuyển giường thành công. Bed ID mới: ',p_new_bed_id);

            END IF;

        END IF;

    END IF;

END //

DELIMITER ;

-- Test 1 - Chuyển khoa thành công
CALL TransferPatientBed(
    1,
    2,
    @new_bed_id,
    @message
);

SELECT @new_bed_id, @message;

-- Test 2 — Bẫy hết giường
CALL TransferPatientBed(
    1,
    3,
    @new_bed_id,
    @message
);

SELECT @new_bed_id, @message;

-- Test 3 — Bẫy bệnh nhân đã xuất viện
-- Bệnh nhân 2 có lịch khám: status = 'Completed'
CALL TransferPatientBed(
    2,
    1,
    @new_bed_id,
    @message
);

SELECT @new_bed_id, @message;

-- Test 4 — Khoa không tồn tại
CALL TransferPatientBed(
    1,
    999,
    @new_bed_id,
    @message
);

SELECT @new_bed_id, @message;