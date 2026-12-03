CREATE DATABASE AI_Freelance_DB;
GO

USE AI_Freelance_DB;
GO

CREATE TABLE Admin_Staff (
    AdminID INT IDENTITY(1,1) PRIMARY KEY,
    FullName VARCHAR(100) NOT NULL,
    Email VARCHAR(120) NOT NULL UNIQUE,
    PasswordHash VARCHAR(255) NOT NULL,
    RoleTitle VARCHAR(50) NOT NULL CHECK (RoleTitle IN ('Super Admin', 'Moderator', 'Finance Manager')),
    CreatedAt DATETIME DEFAULT GETDATE()
);

CREATE TABLE Freelancers (
    FreelancerID INT IDENTITY(1,1) PRIMARY KEY,
    FullName VARCHAR(100) NOT NULL,
    Email VARCHAR(120) NOT NULL UNIQUE,
    PasswordHash VARCHAR(255) NOT NULL,
    HourlyRate DECIMAL(10,2) NOT NULL CHECK (HourlyRate > 0),
    ExperienceYears INT NOT NULL CHECK (ExperienceYears >= 0),
    AvailabilityStatus VARCHAR(20) DEFAULT 'Available' CHECK (AvailabilityStatus IN ('Available', 'Busy', 'Inactive')),
    IsVerified BIT DEFAULT 0,
    JoinedDate DATE DEFAULT CAST(GETDATE() AS DATE)
);

CREATE TABLE Clients (
    ClientID INT IDENTITY(1,1) PRIMARY KEY,
    FullName VARCHAR(100) NOT NULL,
    CompanyName VARCHAR(120) NULL,
    Email VARCHAR(120) NOT NULL UNIQUE,
    PasswordHash VARCHAR(255) NOT NULL,
    Country VARCHAR(60) NOT NULL,
    RegisteredDate DATE DEFAULT CAST(GETDATE() AS DATE)
);

CREATE TABLE AI_Skills (
    SkillID INT IDENTITY(1,1) PRIMARY KEY,
    SkillName VARCHAR(80) NOT NULL UNIQUE,
    DomainCategory VARCHAR(60) NOT NULL CHECK (DomainCategory IN ('Machine Learning', 'Deep Learning', 'NLP', 'Computer Vision', 'Generative AI', 'Data Analytics'))
);

CREATE TABLE Freelancer_Skills (
    FreelancerID INT NOT NULL,
    SkillID INT NOT NULL,
    ProficiencyLevel VARCHAR(20) NOT NULL CHECK (ProficiencyLevel IN ('Beginner', 'Intermediate', 'Expert')),
    PRIMARY KEY (FreelancerID, SkillID),
    FOREIGN KEY (FreelancerID) REFERENCES Freelancers(FreelancerID) ON DELETE CASCADE,
    FOREIGN KEY (SkillID) REFERENCES AI_Skills(SkillID) ON DELETE CASCADE
);

CREATE TABLE AI_Services (
    ServiceID INT IDENTITY(1,1) PRIMARY KEY,
    FreelancerID INT NOT NULL,
    SkillID INT NOT NULL,
    ServiceTitle VARCHAR(150) NOT NULL,
    Description VARCHAR(500) NULL,
    BasePrice DECIMAL(10,2) NOT NULL CHECK (BasePrice > 0),
    DeliveryDays INT NOT NULL CHECK (DeliveryDays > 0),
    FOREIGN KEY (FreelancerID) REFERENCES Freelancers(FreelancerID) ON DELETE CASCADE,
    FOREIGN KEY (SkillID) REFERENCES AI_Skills(SkillID)
);

CREATE TABLE Projects (
    ProjectID INT IDENTITY(1,1) PRIMARY KEY,
    ClientID INT NOT NULL,
    Title VARCHAR(150) NOT NULL,
    Description VARCHAR(1000) NOT NULL,
    Budget DECIMAL(12,2) NOT NULL CHECK (Budget > 0),
    Deadline DATE NOT NULL,
    Status VARCHAR(25) DEFAULT 'Open' CHECK (Status IN ('Open', 'In Progress', 'Completed', 'Cancelled')),
    CreatedAt DATETIME DEFAULT GETDATE(),
    FOREIGN KEY (ClientID) REFERENCES Clients(ClientID)
);

CREATE TABLE Project_Required_Skills (
    ProjectID INT NOT NULL,
    SkillID INT NOT NULL,
    MinProficiency VARCHAR(20) DEFAULT 'Intermediate' CHECK (MinProficiency IN ('Beginner', 'Intermediate', 'Expert')),
    PRIMARY KEY (ProjectID, SkillID),
    FOREIGN KEY (ProjectID) REFERENCES Projects(ProjectID) ON DELETE CASCADE,
    FOREIGN KEY (SkillID) REFERENCES AI_Skills(SkillID)
);

CREATE TABLE Proposals (
    ProposalID INT IDENTITY(1,1) PRIMARY KEY,
    ProjectID INT NOT NULL,
    FreelancerID INT NOT NULL,
    BidAmount DECIMAL(12,2) NOT NULL CHECK (BidAmount > 0),
    EstimatedDays INT NOT NULL CHECK (EstimatedDays > 0),
    CoverNote VARCHAR(600) NULL,
    ProposalStatus VARCHAR(20) DEFAULT 'Pending' CHECK (ProposalStatus IN ('Pending', 'Accepted', 'Rejected')),
    SubmittedAt DATETIME DEFAULT GETDATE(),
    CONSTRAINT UQ_Project_Freelancer_Bid UNIQUE (ProjectID, FreelancerID),
    FOREIGN KEY (ProjectID) REFERENCES Projects(ProjectID) ON DELETE CASCADE,
    FOREIGN KEY (FreelancerID) REFERENCES Freelancers(FreelancerID)
);

CREATE TABLE Project_Assignments (
    AssignmentID INT IDENTITY(1,1) PRIMARY KEY,
    ProjectID INT NOT NULL UNIQUE,
    FreelancerID INT NOT NULL,
    ProposalID INT NOT NULL UNIQUE,
    AgreedAmount DECIMAL(12,2) NOT NULL CHECK (AgreedAmount > 0),
    StartDate DATE DEFAULT CAST(GETDATE() AS DATE),
    PaymentStatus VARCHAR(20) DEFAULT 'Unpaid' CHECK (PaymentStatus IN ('Unpaid', 'Partial', 'Paid')),
    FOREIGN KEY (ProjectID) REFERENCES Projects(ProjectID),
    FOREIGN KEY (FreelancerID) REFERENCES Freelancers(FreelancerID),
    FOREIGN KEY (ProposalID) REFERENCES Proposals(ProposalID)
);

CREATE TABLE Payments (
    PaymentID INT IDENTITY(1,1) PRIMARY KEY,
    AssignmentID INT NOT NULL,
    AmountPaid DECIMAL(12,2) NOT NULL CHECK (AmountPaid > 0),
    PlatformFee DECIMAL(10,2) NOT NULL CHECK (PlatformFee >= 0),
    PaymentMethod VARCHAR(30) NOT NULL CHECK (PaymentMethod IN ('Credit Card', 'Bank Transfer', 'PayPal', 'Escrow')),
    PaidAt DATETIME DEFAULT GETDATE(),
    FOREIGN KEY (AssignmentID) REFERENCES Project_Assignments(AssignmentID)
);

CREATE TABLE Reviews (
    ReviewID INT IDENTITY(1,1) PRIMARY KEY,
    AssignmentID INT NOT NULL UNIQUE,
    ClientID INT NOT NULL,
    FreelancerID INT NOT NULL,
    Rating INT NOT NULL CHECK (Rating BETWEEN 1 AND 5),
    Comment VARCHAR(500) NULL,
    ReviewedAt DATETIME DEFAULT GETDATE(),
    FOREIGN KEY (AssignmentID) REFERENCES Project_Assignments(AssignmentID),
    FOREIGN KEY (ClientID) REFERENCES Clients(ClientID),
    FOREIGN KEY (FreelancerID) REFERENCES Freelancers(FreelancerID)
);

CREATE TABLE Disputes (
    DisputeID INT IDENTITY(1,1) PRIMARY KEY,
    AssignmentID INT NOT NULL,
    RaisedBy VARCHAR(20) NOT NULL CHECK (RaisedBy IN ('Client', 'Freelancer')),
    HandledByAdminID INT NULL,
    Reason VARCHAR(500) NOT NULL,
    ResolutionNotes VARCHAR(500) NULL,
    DisputeStatus VARCHAR(20) DEFAULT 'Open' CHECK (DisputeStatus IN ('Open', 'Under Review', 'Resolved')),
    CreatedAt DATETIME DEFAULT GETDATE(),
    FOREIGN KEY (AssignmentID) REFERENCES Project_Assignments(AssignmentID),
    FOREIGN KEY (HandledByAdminID) REFERENCES Admin_Staff(AdminID)
);

CREATE TABLE Project_Audit_Log (
    AuditID INT IDENTITY(1,1) PRIMARY KEY,
    ProjectID INT NOT NULL,
    OldStatus VARCHAR(25),
    NewStatus VARCHAR(25),
    OldBudget DECIMAL(12,2),
    NewBudget DECIMAL(12,2),
    ChangedAt DATETIME DEFAULT GETDATE()
);
GO
