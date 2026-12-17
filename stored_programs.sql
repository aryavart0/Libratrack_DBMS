-- ============================================================================
-- LibraTrack Library Management System
-- Phase 4: Audit Log Tables & 8 Stored Programs (Cursors, Procedures, Functions, Triggers)
-- Student: Aryavart Sharma | Roll No: 2510993197 | Section: 3G11
-- ============================================================================

USE LibraTrackDB;

-- ============================================================================
-- SUPPORTING AUDIT & SUMMARY LOG TABLES
-- ============================================================================

CREATE TABLE IF NOT EXISTS MembershipRenewalLog (
    LogID INT AUTO_INCREMENT PRIMARY KEY,
    MembershipID INT NOT NULL,
    MemberID INT NOT NULL,
    ActionTaken VARCHAR(50) NOT NULL,
    LoggedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (MembershipID) REFERENCES Membership(MembershipID),
    FOREIGN KEY (MemberID) REFERENCES Member(MemberID)
);

CREATE TABLE IF NOT EXISTS GoalEvaluationAudit (
    EvalID INT AUTO_INCREMENT PRIMARY KEY,
    GoalID INT NOT NULL,
    MemberID INT NOT NULL,
    AchievedValue INT NOT NULL,
    TargetValue INT NOT NULL,
    NewStatus VARCHAR(20) NOT NULL,
    EvaluatedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (GoalID) REFERENCES ReadingGoal(GoalID),
    FOREIGN KEY (MemberID) REFERENCES Member(MemberID)
);

-- ============================================================================
-- COMPONENT A: EXPLICIT CURSORS (2)
-- ============================================================================

-- Cursor 1: Batch Expiration & Auto-Renewal Processor
DELIMITER $$

CREATE PROCEDURE sp_process_expired_memberships (
    IN p_cutoff_date DATE,
    OUT p_processed_count INT
)
BEGIN
    DECLARE v_done INT DEFAULT FALSE;
    DECLARE v_membership_id INT;
    DECLARE v_member_id INT;
    DECLARE v_plan_id INT;
    DECLARE v_end_date DATE;
    DECLARE v_auto_renew BOOLEAN;
    DECLARE v_duration_months INT;

    DECLARE cur_expired CURSOR FOR
        SELECT m.MembershipID, m.MemberID, m.PlanID, m.MembershipEndDate, m.AutoRenew, mp.DurationMonths
        FROM Membership m
        JOIN MembershipPlan mp ON m.PlanID = mp.PlanID
        WHERE m.MembershipStatus = 'Active'
          AND m.MembershipEndDate < p_cutoff_date;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_processed_count = -1;
        RESIGNAL;
    END;

    SET p_processed_count = 0;

    START TRANSACTION;
    OPEN cur_expired;

    read_loop: LOOP
        FETCH cur_expired INTO v_membership_id, v_member_id, v_plan_id, v_end_date, v_auto_renew, v_duration_months;

        IF v_done THEN
            LEAVE read_loop;
        END IF;

        IF v_auto_renew = TRUE THEN
            UPDATE Membership
            SET MembershipStartDate = DATE_ADD(v_end_date, INTERVAL 1 DAY),
                MembershipEndDate = DATE_ADD(v_end_date, INTERVAL v_duration_months MONTH)
            WHERE MembershipID = v_membership_id;

            INSERT INTO MembershipRenewalLog (MembershipID, MemberID, ActionTaken)
            VALUES (v_membership_id, v_member_id, CONCAT('Auto-Renewed for ', v_duration_months, ' months'));
        ELSE
            UPDATE Membership
            SET MembershipStatus = 'Expired'
            WHERE MembershipID = v_membership_id;

            INSERT INTO MembershipRenewalLog (MembershipID, MemberID, ActionTaken)
            VALUES (v_membership_id, v_member_id, 'Marked Expired (AutoRenew Off)');
        END IF;

        SET p_processed_count = p_processed_count + 1;
    END LOOP;

    CLOSE cur_expired;
    COMMIT;
END$$

DELIMITER ;

-- Cursor 2: Individual Reading Goal Achievement Evaluator
DELIMITER $$

CREATE PROCEDURE sp_evaluate_reading_goals (
    IN p_eval_date DATE,
    OUT p_goals_updated INT
)
BEGIN
    DECLARE v_done INT DEFAULT FALSE;
    DECLARE v_goal_id INT;
    DECLARE v_member_id INT;
    DECLARE v_goal_type VARCHAR(50);
    DECLARE v_target_value INT;
    DECLARE v_start_date DATE;
    DECLARE v_target_date DATE;
    DECLARE v_achieved INT DEFAULT 0;
    DECLARE v_new_status VARCHAR(20);

    DECLARE cur_goals CURSOR FOR
        SELECT GoalID, MemberID, GoalType, TargetValue, GoalStartDate, TargetDate
        FROM ReadingGoal
        WHERE GoalStatus = 'In Progress';

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_goals_updated = -1;
        RESIGNAL;
    END;

    SET p_goals_updated = 0;

    START TRANSACTION;
    OPEN cur_goals;

    goal_loop: LOOP
        FETCH cur_goals INTO v_goal_id, v_member_id, v_goal_type, v_target_value, v_start_date, v_target_date;

        IF v_done THEN
            LEAVE goal_loop;
        END IF;

        SELECT COALESCE(
            CASE
                WHEN v_goal_type = 'Books Read' THEN SUM(BooksCompleted)
                WHEN v_goal_type = 'Pages Read' THEN SUM(PagesRead)
                WHEN v_goal_type = 'Reading Minutes' THEN SUM(ProgressReadingMinutes)
                ELSE 0
            END, 0)
        INTO v_achieved
        FROM ReadingProgress
        WHERE MemberID = v_member_id
          AND RecordDate BETWEEN v_start_date AND v_target_date;

        IF v_achieved >= v_target_value THEN
            SET v_new_status = 'Completed';
        ELSEIF p_eval_date > v_target_date THEN
            SET v_new_status = 'Missed';
        ELSE
            SET v_new_status = 'In Progress';
        END IF;

        IF v_new_status <> 'In Progress' THEN
            UPDATE ReadingGoal
            SET GoalStatus = v_new_status
            WHERE GoalID = v_goal_id;

            INSERT INTO GoalEvaluationAudit (GoalID, MemberID, AchievedValue, TargetValue, NewStatus)
            VALUES (v_goal_id, v_member_id, v_achieved, v_target_value, v_new_status);

            SET p_goals_updated = p_goals_updated + 1;
        END IF;
    END LOOP;

    CLOSE cur_goals;
    COMMIT;
END$$

DELIMITER ;

-- ============================================================================
-- COMPONENT B: STORED PROCEDURES (2)
-- ============================================================================

-- Stored Procedure 1: Transactional Member Enrollment & Payment Processor
DELIMITER $$

CREATE PROCEDURE sp_enroll_member_membership (
    IN p_membership_id INT,
    IN p_payment_id INT,
    IN p_member_id INT,
    IN p_plan_id INT,
    IN p_start_date DATE,
    IN p_auto_renew BOOLEAN,
    IN p_pay_method VARCHAR(30),
    IN p_txn_ref VARCHAR(60),
    OUT p_status_msg VARCHAR(150)
)
BEGIN
    DECLARE v_member_status VARCHAR(20);
    DECLARE v_plan_status VARCHAR(20);
    DECLARE v_duration INT;
    DECLARE v_price DECIMAL(10, 2);
    DECLARE v_end_date DATE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 p_status_msg = MESSAGE_TEXT;
        ROLLBACK;
        SET p_status_msg = CONCAT('Enrollment Failed: ', p_status_msg);
    END;

    START TRANSACTION;

    -- 1. Verify Member exists and is Active
    SELECT MemberStatus INTO v_member_status
    FROM Member WHERE MemberID = p_member_id;

    IF v_member_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'MemberID does not exist.';
    ELSEIF v_member_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Suspended or Inactive member cannot enroll.';
    END IF;

    -- 2. Verify MembershipPlan exists and is Active
    SELECT PlanStatus, DurationMonths, Price
    INTO v_plan_status, v_duration, v_price
    FROM MembershipPlan WHERE PlanID = p_plan_id;

    IF v_plan_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'PlanID does not exist.';
    ELSEIF v_plan_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Selected membership plan is inactive.';
    END IF;

    -- 3. Calculate EndDate and insert Membership
    SET v_end_date = DATE_ADD(p_start_date, INTERVAL v_duration MONTH);

    INSERT INTO Membership (
        MembershipID, MemberID, PlanID, MembershipStartDate,
        MembershipEndDate, MembershipStatus, AutoRenew
    ) VALUES (
        p_membership_id, p_member_id, p_plan_id, p_start_date,
        v_end_date, 'Active', p_auto_renew
    );

    -- 4. Insert corresponding Payment record
    INSERT INTO Payment (
        PaymentID, MembershipID, Amount, PaymentDate,
        PaymentMethod, PaymentStatus, TransactionReference
    ) VALUES (
        p_payment_id, p_membership_id, v_price, NOW(),
        p_pay_method, 'Success', p_txn_ref
    );

    COMMIT;
    SET p_status_msg = CONCAT('Success: Membership ', p_membership_id, ' active until ', v_end_date);
END$$

DELIMITER ;

-- Stored Procedure 2: Capacity-Controlled Library Session Check-In
DELIMITER $$

CREATE PROCEDURE sp_record_session_attendance (
    IN p_attendance_id INT,
    IN p_member_id INT,
    IN p_session_id INT,
    IN p_att_status VARCHAR(20),
    OUT p_seats_left INT,
    OUT p_result_msg VARCHAR(150)
)
BEGIN
    DECLARE v_session_status VARCHAR(20);
    DECLARE v_capacity INT;
    DECLARE v_booked_count INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 p_result_msg = MESSAGE_TEXT;
        ROLLBACK;
        SET p_seats_left = -1;
        SET p_result_msg = CONCAT('Check-In Error: ', p_result_msg);
    END;

    START TRANSACTION;

    -- Lock session row to prevent concurrent overbooking
    SELECT SessionStatus, Capacity
    INTO v_session_status, v_capacity
    FROM LibrarySession
    WHERE SessionID = p_session_id
    FOR UPDATE;

    IF v_session_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'LibrarySession does not exist.';
    ELSEIF v_session_status = 'Cancelled' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot register attendance for a cancelled session.';
    END IF;

    -- Count current confirmed attendees
    SELECT COUNT(*) INTO v_booked_count
    FROM Attendance
    WHERE SessionID = p_session_id
      AND AttendanceStatus IN ('Present', 'Registered');

    IF v_booked_count >= v_capacity THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Session has reached maximum seat capacity.';
    END IF;

    INSERT INTO Attendance (AttendanceID, MemberID, SessionID, CheckinTime, AttendanceStatus)
    VALUES (p_attendance_id, p_member_id, p_session_id, NOW(), p_att_status);

    SET p_seats_left = v_capacity - (v_booked_count + 1);
    COMMIT;
    SET p_result_msg = CONCAT('Attendance recorded. Remaining seats: ', p_seats_left);
END$$

DELIMITER ;

-- ============================================================================
-- COMPONENT C: USER-DEFINED FUNCTIONS (2)
-- ============================================================================

-- Function 1: Reading Plan Total Study Duration Calculator
DELIMITER $$

CREATE FUNCTION fn_get_plan_total_minutes (p_reading_plan_id INT)
RETURNS INT
READS SQL DATA
DETERMINISTIC
BEGIN
    DECLARE v_plan_exists INT DEFAULT 0;
    DECLARE v_total_minutes INT DEFAULT 0;

    SELECT COUNT(*) INTO v_plan_exists
    FROM ReadingPlan
    WHERE ReadingPlanID = p_reading_plan_id;

    IF v_plan_exists = 0 THEN
        RETURN -1; -- Sentinel value indicating invalid ReadingPlanID
    END IF;

    SELECT COALESCE(SUM(PlanReadingMinutes), 0)
    INTO v_total_minutes
    FROM PlanBook
    WHERE ReadingPlanID = p_reading_plan_id;

    RETURN v_total_minutes;
END$$

DELIMITER ;

-- Function 2: Member Reading Goal Completion Percentage Calculator
DELIMITER $$

CREATE FUNCTION fn_member_goal_completion_pct (p_goal_id INT)
RETURNS DECIMAL(5, 2)
READS SQL DATA
BEGIN
    DECLARE v_member_id INT;
    DECLARE v_goal_type VARCHAR(50);
    DECLARE v_target_value INT;
    DECLARE v_start_date DATE;
    DECLARE v_target_date DATE;
    DECLARE v_actual_value INT DEFAULT 0;
    DECLARE v_pct DECIMAL(6, 2);

    DECLARE EXIT HANDLER FOR NOT FOUND
    BEGIN
        RETURN NULL;
    END;

    SELECT MemberID, GoalType, TargetValue, GoalStartDate, TargetDate
    INTO v_member_id, v_goal_type, v_target_value, v_start_date, v_target_date
    FROM ReadingGoal
    WHERE GoalID = p_goal_id;

    IF v_target_value IS NULL OR v_target_value <= 0 THEN
        RETURN 0.00;
    END IF;

    SELECT COALESCE(
        CASE
            WHEN v_goal_type = 'Books Read' THEN SUM(BooksCompleted)
            WHEN v_goal_type = 'Pages Read' THEN SUM(PagesRead)
            WHEN v_goal_type = 'Reading Minutes' THEN SUM(ProgressReadingMinutes)
            ELSE 0
        END, 0)
    INTO v_actual_value
    FROM ReadingProgress
    WHERE MemberID = v_member_id
      AND RecordDate BETWEEN v_start_date AND v_target_date;

    SET v_pct = (v_actual_value / v_target_value) * 100;

    IF v_pct > 100.00 THEN
        RETURN 100.00;
    END IF;

    RETURN ROUND(v_pct, 2);
END$$

DELIMITER ;

-- ============================================================================
-- COMPONENT D: DATABASE TRIGGERS (2)
-- ============================================================================

-- Trigger 1: Pre-Insert Session Attendance Eligibility & Capacity Guard
DELIMITER $$

CREATE TRIGGER trg_before_attendance_insert
BEFORE INSERT ON Attendance
FOR EACH ROW
BEGIN
    DECLARE v_member_status VARCHAR(20);
    DECLARE v_active_mem INT DEFAULT 0;
    DECLARE v_session_stat VARCHAR(20);
    DECLARE v_capacity INT;
    DECLARE v_current_count INT;

    -- 1. Check Member status
    SELECT MemberStatus INTO v_member_status
    FROM Member WHERE MemberID = NEW.MemberID;

    IF v_member_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Trigger Blocked: Member account is Suspended or Inactive.';
    END IF;

    -- 2. Verify Member holds at least one Active Membership
    SELECT COUNT(*) INTO v_active_mem
    FROM Membership
    WHERE MemberID = NEW.MemberID
      AND MembershipStatus = 'Active'
      AND CURRENT_DATE BETWEEN MembershipStartDate AND MembershipEndDate;

    IF v_active_mem = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Trigger Blocked: Member does not have a valid active membership.';
    END IF;

    -- 3. Verify LibrarySession status and capacity
    SELECT SessionStatus, Capacity INTO v_session_stat, v_capacity
    FROM LibrarySession WHERE SessionID = NEW.SessionID;

    IF v_session_stat = 'Cancelled' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Trigger Blocked: Cannot log attendance for a cancelled session.';
    END IF;

    SELECT COUNT(*) INTO v_current_count
    FROM Attendance
    WHERE SessionID = NEW.SessionID
      AND AttendanceStatus IN ('Present', 'Registered');

    IF v_current_count >= v_capacity THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Trigger Blocked: Library session capacity exceeded.';
    END IF;
END$$

DELIMITER ;

-- Trigger 2: Automatic Reading Progress Logger on Plan Completion
DELIMITER $$

CREATE TRIGGER trg_after_member_plan_update
AFTER UPDATE ON MemberReadingPlan
FOR EACH ROW
BEGIN
    DECLARE v_books_count INT DEFAULT 0;
    DECLARE v_total_pages INT DEFAULT 0;
    DECLARE v_total_minutes INT DEFAULT 0;
    DECLARE v_next_prog_id INT DEFAULT 1;
    DECLARE v_plan_name VARCHAR(100);

    -- Fire only when status transitions into 'Completed'
    IF OLD.MemberPlanStatus <> 'Completed' AND NEW.MemberPlanStatus = 'Completed' THEN
        IF NEW.CompletionDate IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Trigger Blocked: CompletionDate must be set when marking plan Completed.';
        END IF;

        SELECT ReadingPlanName INTO v_plan_name
        FROM ReadingPlan WHERE ReadingPlanID = NEW.ReadingPlanID;

        SELECT COUNT(*), COALESCE(SUM(TargetPages), 0), COALESCE(SUM(PlanReadingMinutes), 0)
        INTO v_books_count, v_total_pages, v_total_minutes
        FROM PlanBook
        WHERE ReadingPlanID = NEW.ReadingPlanID;

        SELECT COALESCE(MAX(ProgressID), 1100) + 1 INTO v_next_prog_id
        FROM ReadingProgress;

        INSERT INTO ReadingProgress (
            ProgressID, MemberID, RecordDate, BooksCompleted,
            PagesRead, ProgressReadingMinutes, ProgressNotes
        ) VALUES (
            v_next_prog_id, NEW.MemberID, NEW.CompletionDate, v_books_count,
            v_total_pages, v_total_minutes,
            CONCAT('Auto-logged upon completing Reading Plan: ', v_plan_name)
        );
    END IF;
END$$

DELIMITER ;
