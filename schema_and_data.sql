-- ============================================================================
-- LibraTrack Library Management System
-- Phase 3: 15 BCNF Normalized Relations & Sample Data (MySQL 8.0+)
-- Student: Aryavart Sharma | Roll No: 2510993197 | Section: 3G11
-- ============================================================================

DROP DATABASE IF EXISTS LibraTrackDB;
CREATE DATABASE LibraTrackDB;
USE LibraTrackDB;

-- 1. Member
CREATE TABLE Member (
    MemberID INT PRIMARY KEY,
    MemberFName VARCHAR(50) NOT NULL,
    MemberLName VARCHAR(50) NOT NULL,
    Email VARCHAR(100) NOT NULL UNIQUE,
    JoinDate DATE NOT NULL DEFAULT (CURRENT_DATE),
    MemberStatus VARCHAR(20) NOT NULL DEFAULT 'Active',
    CHECK (MemberStatus IN ('Active', 'Inactive', 'Suspended'))
);

-- 2. MemberPhone (Multivalued Attribute)
CREATE TABLE MemberPhone (
    MemberID INT NOT NULL,
    Phone VARCHAR(20) NOT NULL,
    PRIMARY KEY (MemberID, Phone),
    FOREIGN KEY (MemberID) REFERENCES Member(MemberID) ON DELETE CASCADE
);

-- 3. Librarian
CREATE TABLE Librarian (
    LibrarianID INT PRIMARY KEY,
    LibrarianFName VARCHAR(50) NOT NULL,
    LibrarianLName VARCHAR(50) NOT NULL,
    LibrarianPhone VARCHAR(20) NOT NULL,
    Specialization VARCHAR(100) NOT NULL,
    Certification VARCHAR(100),
    ExperienceYears INT NOT NULL DEFAULT 0,
    CHECK (ExperienceYears >= 0)
);

-- 4. MembershipPlan
CREATE TABLE MembershipPlan (
    PlanID INT PRIMARY KEY,
    PlanName VARCHAR(80) NOT NULL UNIQUE,
    DurationMonths INT NOT NULL,
    Price DECIMAL(10, 2) NOT NULL,
    AccessType VARCHAR(50) NOT NULL,
    PlanStatus VARCHAR(20) NOT NULL DEFAULT 'Active',
    CHECK (DurationMonths > 0),
    CHECK (Price >= 0),
    CHECK (PlanStatus IN ('Active', 'Inactive'))
);

-- 5. Membership
CREATE TABLE Membership (
    MembershipID INT PRIMARY KEY,
    MemberID INT NOT NULL,
    PlanID INT NOT NULL,
    MembershipStartDate DATE NOT NULL,
    MembershipEndDate DATE NOT NULL,
    MembershipStatus VARCHAR(20) NOT NULL DEFAULT 'Active',
    AutoRenew BOOLEAN NOT NULL DEFAULT FALSE,
    CHECK (MembershipEndDate > MembershipStartDate),
    CHECK (MembershipStatus IN ('Active', 'Expired', 'Cancelled', 'Paused')),
    FOREIGN KEY (MemberID) REFERENCES Member(MemberID) ON DELETE RESTRICT,
    FOREIGN KEY (PlanID) REFERENCES MembershipPlan(PlanID) ON DELETE RESTRICT
);

-- 6. Payment
CREATE TABLE Payment (
    PaymentID INT PRIMARY KEY,
    MembershipID INT NOT NULL,
    Amount DECIMAL(10, 2) NOT NULL,
    PaymentDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PaymentMethod VARCHAR(30) NOT NULL,
    PaymentStatus VARCHAR(20) NOT NULL DEFAULT 'Pending',
    TransactionReference VARCHAR(60) NOT NULL UNIQUE,
    CHECK (Amount > 0),
    CHECK (PaymentStatus IN ('Pending', 'Success', 'Failed', 'Refunded')),
    FOREIGN KEY (MembershipID) REFERENCES Membership(MembershipID) ON DELETE RESTRICT
);

-- 7. ReadingPlan
CREATE TABLE ReadingPlan (
    ReadingPlanID INT PRIMARY KEY,
    LibrarianID INT NOT NULL,
    ReadingPlanName VARCHAR(100) NOT NULL,
    PlanGoalType VARCHAR(50) NOT NULL,
    PlanDifficultyLevel VARCHAR(20) NOT NULL,
    CreatedDate DATE NOT NULL DEFAULT (CURRENT_DATE),
    DurationWeeks INT NOT NULL,
    CHECK (PlanDifficultyLevel IN ('Beginner', 'Intermediate', 'Advanced')),
    CHECK (DurationWeeks > 0),
    FOREIGN KEY (LibrarianID) REFERENCES Librarian(LibrarianID) ON DELETE RESTRICT
);

-- 8. Book
CREATE TABLE Book (
    BookID INT PRIMARY KEY,
    Title VARCHAR(150) NOT NULL,
    Author VARCHAR(100) NOT NULL,
    Genre VARCHAR(50) NOT NULL,
    ISBN VARCHAR(20) UNIQUE,
    PublicationYear INT,
    BookDifficultyLevel VARCHAR(20) NOT NULL,
    CHECK (BookDifficultyLevel IN ('Beginner', 'Intermediate', 'Advanced'))
);

-- 9. PlanBook (Weak Entity dependent on ReadingPlan)
CREATE TABLE PlanBook (
    ReadingPlanID INT NOT NULL,
    SequenceNo INT NOT NULL,
    BookID INT NOT NULL,
    TargetPages INT NOT NULL,
    PlanReadingMinutes INT NOT NULL,
    PlanBookNotes VARCHAR(255),
    PRIMARY KEY (ReadingPlanID, SequenceNo),
    CHECK (SequenceNo > 0),
    CHECK (TargetPages >= 0),
    CHECK (PlanReadingMinutes >= 0),
    FOREIGN KEY (ReadingPlanID) REFERENCES ReadingPlan(ReadingPlanID) ON DELETE CASCADE,
    FOREIGN KEY (BookID) REFERENCES Book(BookID) ON DELETE RESTRICT
);

-- 10. MemberReadingPlan
CREATE TABLE MemberReadingPlan (
    MemberID INT NOT NULL,
    ReadingPlanID INT NOT NULL,
    AssignedDate DATE NOT NULL DEFAULT (CURRENT_DATE),
    CompletionDate DATE NULL,
    MemberPlanStatus VARCHAR(20) NOT NULL DEFAULT 'In Progress',
    PRIMARY KEY (MemberID, ReadingPlanID),
    CHECK (MemberPlanStatus IN ('In Progress', 'Completed', 'Dropped')),
    FOREIGN KEY (MemberID) REFERENCES Member(MemberID) ON DELETE CASCADE,
    FOREIGN KEY (ReadingPlanID) REFERENCES ReadingPlan(ReadingPlanID) ON DELETE RESTRICT
);

-- 11. LibrarySession
CREATE TABLE LibrarySession (
    SessionID INT PRIMARY KEY,
    LibrarianID INT NOT NULL,
    SessionDateTime DATETIME NOT NULL,
    SessionType VARCHAR(80) NOT NULL,
    DurationMinutes INT NOT NULL,
    Capacity INT NOT NULL,
    SessionStatus VARCHAR(20) NOT NULL DEFAULT 'Scheduled',
    CHECK (DurationMinutes > 0),
    CHECK (Capacity > 0),
    CHECK (SessionStatus IN ('Scheduled', 'Completed', 'Cancelled')),
    FOREIGN KEY (LibrarianID) REFERENCES Librarian(LibrarianID) ON DELETE RESTRICT
);

-- 12. Attendance
CREATE TABLE Attendance (
    AttendanceID INT PRIMARY KEY,
    MemberID INT NOT NULL,
    SessionID INT NOT NULL,
    CheckinTime DATETIME NULL,
    AttendanceStatus VARCHAR(20) NOT NULL DEFAULT 'Registered',
    UNIQUE (MemberID, SessionID),
    CHECK (AttendanceStatus IN ('Registered', 'Present', 'Absent', 'Cancelled')),
    FOREIGN KEY (MemberID) REFERENCES Member(MemberID) ON DELETE CASCADE,
    FOREIGN KEY (SessionID) REFERENCES LibrarySession(SessionID) ON DELETE CASCADE
);

-- 13. ReadingGoal
CREATE TABLE ReadingGoal (
    GoalID INT PRIMARY KEY,
    MemberID INT NOT NULL,
    GoalType VARCHAR(50) NOT NULL,
    TargetValue INT NOT NULL,
    TargetUnit VARCHAR(30) NOT NULL,
    GoalStartDate DATE NOT NULL,
    TargetDate DATE NOT NULL,
    GoalStatus VARCHAR(20) NOT NULL DEFAULT 'In Progress',
    CHECK (TargetValue > 0),
    CHECK (TargetDate >= GoalStartDate),
    CHECK (GoalStatus IN ('In Progress', 'Completed', 'Missed', 'Abandoned')),
    FOREIGN KEY (MemberID) REFERENCES Member(MemberID) ON DELETE CASCADE
);

-- 14. ReadingProgress
CREATE TABLE ReadingProgress (
    ProgressID INT PRIMARY KEY,
    MemberID INT NOT NULL,
    RecordDate DATE NOT NULL,
    BooksCompleted INT NOT NULL DEFAULT 0,
    PagesRead INT NOT NULL DEFAULT 0,
    ProgressReadingMinutes INT NOT NULL DEFAULT 0,
    ProgressNotes VARCHAR(255),
    CHECK (BooksCompleted >= 0),
    CHECK (PagesRead >= 0),
    CHECK (ProgressReadingMinutes >= 0),
    FOREIGN KEY (MemberID) REFERENCES Member(MemberID) ON DELETE CASCADE
);

-- 15. PlanGoal (M:N Associative Relation)
CREATE TABLE PlanGoal (
    ReadingPlanID INT NOT NULL,
    GoalID INT NOT NULL,
    PRIMARY KEY (ReadingPlanID, GoalID),
    FOREIGN KEY (ReadingPlanID) REFERENCES ReadingPlan(ReadingPlanID) ON DELETE CASCADE,
    FOREIGN KEY (GoalID) REFERENCES ReadingGoal(GoalID) ON DELETE CASCADE
);

-- ============================================================================
-- SAMPLE DATA INSERTS
-- ============================================================================

INSERT INTO Member VALUES
(101, 'Aarav', 'Verma', 'aarav.verma@example.com', '2026-01-10', 'Active'),
(102, 'Meera', 'Kapoor', 'meera.kapoor@example.com', '2026-02-15', 'Active'),
(103, 'Rohan', 'Nair', 'rohan.nair@example.com', '2026-03-01', 'Active');

INSERT INTO MemberPhone VALUES
(101, '+91-9811100001'),
(101, '+91-9811100002'),
(102, '+91-9822200003');

INSERT INTO Librarian VALUES
(201, 'Ananya', 'Sen', '+91-9833300010', 'Data Science & AI Literature', 'MLIS Certified', 8),
(202, 'Vikram', 'Rao', '+91-9833300011', 'Classic Fiction & Philosophy', 'M.Lib.Sc', 12);

INSERT INTO MembershipPlan VALUES
(301, 'Standard Annual', 12, 1200.00, 'Physical + Digital', 'Active'),
(302, 'Premium Research', 12, 2400.00, 'All Access + Workshops', 'Active');

INSERT INTO Membership VALUES
(401, 101, 302, '2026-01-10', '2027-01-09', 'Active', TRUE),
(402, 102, 301, '2026-02-15', '2027-02-14', 'Active', FALSE);

INSERT INTO Payment VALUES
(501, 401, 2400.00, '2026-01-10 10:15:00', 'UPI', 'Success', 'TXN998877661'),
(502, 402, 1200.00, '2026-02-15 14:30:00', 'Credit Card', 'Success', 'TXN998877662');

INSERT INTO ReadingPlan VALUES
(601, 201, 'Foundations of Database Systems', 'Technical Mastery', 'Intermediate', '2026-01-12', 6),
(602, 202, 'Modern World Classics', 'Literary Exploration', 'Beginner', '2026-02-01', 4);

INSERT INTO Book VALUES
(701, 'Database System Concepts', 'Abraham Silberschatz', 'Computer Science', '978-0078022159', 2019, 'Intermediate'),
(702, 'Designing Data-Intensive Applications', 'Martin Kleppmann', 'Computer Science', '978-1449373320', 2017, 'Advanced'),
(703, '1984', 'George Orwell', 'Dystopian Fiction', '978-0451524935', 1949, 'Beginner');

INSERT INTO PlanBook VALUES
(601, 1, 701, 250, 420, 'Focus on ER Modeling and Normalization chapters'),
(601, 2, 702, 300, 500, 'Read storage engines and replication chapters'),
(602, 1, 703, 328, 360, 'Complete reading with weekly reflection notes');

INSERT INTO MemberReadingPlan VALUES
(101, 601, '2026-01-15', NULL, 'In Progress'),
(102, 602, '2026-02-20', '2026-03-18', 'Completed');

INSERT INTO LibrarySession VALUES
(801, 201, '2026-03-10 17:00:00', 'Schema Design Workshop', 90, 25, 'Completed'),
(802, 202, '2026-03-25 16:00:00', 'Orwell Book Club', 60, 20, 'Scheduled');

INSERT INTO Attendance VALUES
(901, 101, 801, '2026-03-10 16:55:00', 'Present'),
(902, 102, 802, NULL, 'Present');

INSERT INTO ReadingGoal VALUES
(1001, 101, 'Books Read', 12, 'Books', '2026-01-01', '2026-12-31', 'In Progress'),
(1002, 102, 'Pages Read', 2000, 'Pages', '2026-02-01', '2026-06-30', 'In Progress');

INSERT INTO ReadingProgress VALUES
(1101, 101, '2026-02-15', 5, 550, 840, 'Completed core relational model chapters'),
(1102, 102, '2026-03-18', 4, 2050, 1920, 'Finished classic fiction reading milestone');

INSERT INTO PlanGoal VALUES
(601, 1001),
(602, 1002);
