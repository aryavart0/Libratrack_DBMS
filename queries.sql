-- ============================================================================
-- LibraTrack Library Management System
-- Phase 3: Lossless-Join Verification & Analytical SQL Queries (MySQL 8.0+)
-- ============================================================================

USE LibraTrackDB;

-- Query A: Lossless-Join Verification (Member + Membership + MembershipPlan + Payment)
SELECT
    m.MemberID,
    CONCAT(m.MemberFName, ' ', m.MemberLName) AS MemberName,
    mp.PlanName,
    ms.MembershipStatus,
    p.Amount,
    p.PaymentStatus,
    p.TransactionReference
FROM Member m
JOIN Membership ms ON m.MemberID = ms.MemberID
JOIN MembershipPlan mp ON ms.PlanID = mp.PlanID
JOIN Payment p ON ms.MembershipID = p.MembershipID;

-- Query B: Reading Plan Curriculum Reconstruction (ReadingPlan + Librarian + PlanBook + Book)
SELECT
    rp.ReadingPlanName,
    CONCAT(l.LibrarianFName, ' ', l.LibrarianLName) AS CreatedBy,
    pb.SequenceNo,
    b.Title AS BookTitle,
    b.Author,
    pb.TargetPages,
    pb.PlanReadingMinutes
FROM ReadingPlan rp
JOIN Librarian l ON rp.LibrarianID = l.LibrarianID
JOIN PlanBook pb ON rp.ReadingPlanID = pb.ReadingPlanID
JOIN Book b ON pb.BookID = b.BookID
ORDER BY rp.ReadingPlanID, pb.SequenceNo;

-- Query C: Member Session Attendance & Reading Progress Summary
SELECT
    CONCAT(m.MemberFName, ' ', m.MemberLName) AS MemberName,
    ls.SessionType,
    a.AttendanceStatus,
    rg.GoalType,
    rg.TargetValue,
    rp.PagesRead
FROM Member m
JOIN Attendance a ON m.MemberID = a.MemberID
JOIN LibrarySession ls ON a.SessionID = ls.SessionID
LEFT JOIN ReadingGoal rg ON m.MemberID = rg.MemberID
LEFT JOIN ReadingProgress rp ON m.MemberID = rp.MemberID;
