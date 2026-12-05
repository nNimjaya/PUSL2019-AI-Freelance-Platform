/*
   ROLE 3 - Core Sample Data
  remember to Run AFTER 01_schema_ddl.sql, 03_triggers.sql, and 04a_fn_CalculatePlatformFee.sql.
   */
USE AI_Freelance_DB;
GO

-- 1. Admin_Staff (10 rows)
INSERT INTO Admin_Staff (FullName, Email, PasswordHash, RoleTitle) VALUES
('Nimal Perera',        'nimal.perera@aifreelancehub.com',      'pbkdf2$adm01$8a9f4b2c1d3e5f60718293a4b5c6d7e8', 'Super Admin'),
('Chamari Silva',       'chamari.silva@aifreelancehub.com',     'pbkdf2$adm02$9b0e5c3d2e4f60718293a4b5c6d7e8f9', 'Super Admin'),
('Kasun Fernando',      'kasun.fernando@aifreelancehub.com',    'pbkdf2$adm03$1c2d3e4f5061728394a5b6c7d8e9f0a1', 'Moderator'),
('Dilini Jayawardena',  'dilini.j@aifreelancehub.com',          'pbkdf2$adm04$2d3e4f5061728394a5b6c7d8e9f0a1b2', 'Moderator'),
('Tharindu Bandara',    'tharindu.b@aifreelancehub.com',        'pbkdf2$adm05$3e4f5061728394a5b6c7d8e9f0a1b2c3', 'Moderator'),
('Sachini Wickrama',    'sachini.w@aifreelancehub.com',         'pbkdf2$adm06$4f5061728394a5b6c7d8e9f0a1b2c3d4', 'Finance Manager'),
('Roshan Senanayake',   'roshan.s@aifreelancehub.com',          'pbkdf2$adm07$5061728394a5b6c7d8e9f0a1b2c3d4e5', 'Finance Manager'),
('Amaya De Silva',      'amaya.ds@aifreelancehub.com',          'pbkdf2$adm08$61728394a5b6c7d8e9f0a1b2c3d4e5f6', 'Moderator'),
('Dinesh Rajapaksa',    'dinesh.r@aifreelancehub.com',          'pbkdf2$adm09$728394a5b6c7d8e9f0a1b2c3d4e5f607', 'Finance Manager'),
('Harshani Gunasekara', 'harshani.g@aifreelancehub.com',        'pbkdf2$adm10$8394a5b6c7d8e9f0a1b2c3d4e5f60718', 'Moderator');
GO

-- 2. Freelancers (12 rows  mix of Available/Busy/Inactive and Verified/Unverified)
INSERT INTO Freelancers (FullName, Email, PasswordHash, HourlyRate, ExperienceYears, AvailabilityStatus, IsVerified, JoinedDate) VALUES
('Kavindu Rathnayake',  'kavindu.ml@freelance.io',       'pbkdf2$frl01$a1b2c3d4e5f60718293a4b5c6d7e8f90', 65.00, 6, 'Available', 1, '2026-01-12'),
('Ananya Sharma',       'ananya.dl@freelance.io',        'pbkdf2$frl02$b2c3d4e5f60718293a4b5c6d7e8f90a1', 80.00, 8, 'Available', 1, '2026-01-25'),
('Liam O''Connor',      'liam.nlp@freelance.io',         'pbkdf2$frl03$c3d4e5f60718293a4b5c6d7e8f90a1b2', 75.00, 5, 'Available', 1, '2026-02-04'),
('Mei Lin Chen',        'meilin.cv@freelance.io',        'pbkdf2$frl04$d4e5f60718293a4b5c6d7e8f90a1b2c3', 90.00, 7, 'Available', 1, '2026-02-18'),
('Sanduni Herath',      'sanduni.genai@freelance.io',    'pbkdf2$frl05$e5f60718293a4b5c6d7e8f90a1b2c3d4', 85.00, 4, 'Available', 1, '2026-03-02'),
('Marcus Weber',        'marcus.analytics@freelance.io', 'pbkdf2$frl06$f60718293a4b5c6d7e8f90a1b2c3d4e5', 60.00, 6, 'Available', 1, '2026-03-15'),
('Ravisha Wijesinghe',  'ravisha.ai@freelance.io',       'pbkdf2$frl07$0718293a4b5c6d7e8f90a1b2c3d4e5f6', 45.00, 3, 'Available', 1, '2026-04-01'),
('Omar Al-Mansoor',     'omar.vision@freelance.io',      'pbkdf2$frl08$18293a4b5c6d7e8f90a1b2c3d4e5f607', 55.00, 4, 'Busy',      1, '2026-04-19'),
('Sofia Rossi',         'sofia.llm@freelance.io',        'pbkdf2$frl09$293a4b5c6d7e8f90a1b2c3d4e5f60718', 70.00, 5, 'Busy',      1, '2026-05-08'),
('Dinuka Gamage',       'dinuka.data@freelance.io',      'pbkdf2$frl10$3a4b5c6d7e8f90a1b2c3d4e5f6071829', 35.00, 2, 'Available', 0, '2026-06-14'),
('Elena Petrova',       'elena.torch@freelance.io',      'pbkdf2$frl11$4b5c6d7e8f90a1b2c3d4e5f60718293a', 95.00, 9, 'Available', 0, '2026-07-22'),
('Thilina Karunaratne', 'thilina.cv@freelance.io',       'pbkdf2$frl12$5c6d7e8f90a1b2c3d4e5f60718293a4b', 40.00, 1, 'Inactive',  0, '2026-08-30');
GO

-- 3. Clients (12 rows  organizations + individual clients)
INSERT INTO Clients (FullName, CompanyName, Email, PasswordHash, Country, RegisteredDate) VALUES
('Ruwan Dissanayake', 'Ceylon FinTech Labs',       'ruwan@ceylonfintech.lk',      'pbkdf2$cli01$aa11bb22cc33dd44ee55ff6600112233', 'Sri Lanka',      '2026-01-10'),
('Sarah Jenkins',     'NorthStar Health AI',       's.jenkins@northstarai.co.uk', 'pbkdf2$cli02$bb22cc33dd44ee55ff660011223344aa', 'United Kingdom', '2026-01-22'),
('Daniel Brooks',     'Apex Retail Analytics',     'dbrooks@apexretail.com',      'pbkdf2$cli03$cc33dd44ee55ff660011223344aabb11', 'United States',  '2026-02-05'),
('Priya Nair',        'Meridian Logistics Tech',   'priya.nair@meridianlog.sg',   'pbkdf2$cli04$dd44ee55ff660011223344aabb11cc22', 'Singapore',      '2026-02-19'),
('Lukas Lindqvist',   'Nordic Vision Systems',     'lukas@nordicvision.se',       'pbkdf2$cli05$ee55ff660011223344aabb11cc22dd33', 'Sweden',         '2026-03-04'),
('Aisha Patel',       'Lumina EdTech Solutions',   'aisha@luminaedtech.com.au',   'pbkdf2$cli06$ff660011223344aabb11cc22dd33ee44', 'Australia',      '2026-03-18'),
('Gayan Samaraweera', 'Lanka AgriSense',           'gayan@agrisense.lk',          'pbkdf2$cli07$0011223344aabb11cc22dd33ee44ff55', 'Sri Lanka',      '2026-04-02'),
('Hannah Müller',     'RheinMed Diagnostics',      'h.mueller@rheinmed.de',       'pbkdf2$cli08$11223344aabb11cc22dd33ee44ff5566', 'Germany',        '2026-04-21'),
('Kenji Takahashi',   'Kansai Robotics Corp',      'kenji@kansairobotics.jp',     'pbkdf2$cli09$223344aabb11cc22dd33ee44ff556677', 'Japan',          '2026-05-11'),
('Chloe Martin',      NULL,                        'chloe.martin.ai@gmail.com',   'pbkdf2$cli10$3344aabb11cc22dd33ee44ff55667788', 'Canada',         '2026-06-03'),
('Tariq Hassan',      'Crescent Cloud Ventures',   'tariq@crescentcloud.ae',      'pbkdf2$cli11$44aabb11cc22dd33ee44ff5566778899', 'UAE',            '2026-07-09'),
('Nadeesha Perera',   NULL,                        'nadeesha.p@outlook.com',      'pbkdf2$cli12$55bb11cc22dd33ee44ff5566778899aa', 'Sri Lanka',      '2026-08-15');
GO

-- 4. AI_Skills (12 rows - 2 skills for each of the 6 DomainCategory values)
INSERT INTO AI_Skills (SkillName, DomainCategory) VALUES
('Predictive Modeling',          'Machine Learning'),   -- SkillID 1
('Scikit-Learn & XGBoost',       'Machine Learning'),   -- SkillID 2
('PyTorch Neural Networks',      'Deep Learning'),      -- SkillID 3
('TensorFlow & Keras',           'Deep Learning'),      -- SkillID 4
('Text Classification & NER',    'NLP'),                -- SkillID 5
('Transformer Fine-Tuning',      'NLP'),                -- SkillID 6
('Object Detection (YOLO)',      'Computer Vision'),    -- SkillID 7
('Medical Image Segmentation',   'Computer Vision'),    -- SkillID 8
('RAG & LLM Agents',             'Generative AI'),      -- SkillID 9
('Prompt Engineering & Eval',    'Generative AI'),      -- SkillID 10
('Power BI & SQL Analytics',     'Data Analytics'),     -- SkillID 11
('Time-Series Forecasting',      'Data Analytics');     -- SkillID 12
GO

-- 5. Freelancer_Skills (composite PK FreelancerID + SkillID)
INSERT INTO Freelancer_Skills (FreelancerID, SkillID, ProficiencyLevel) VALUES
-- Kavindu (ML + GenAI)
(1,  1, 'Expert'),
(1,  2, 'Expert'),
(1,  9, 'Intermediate'),
-- Ananya (DL + CV)
(2,  3, 'Expert'),
(2,  4, 'Intermediate'),
(2,  7, 'Expert'),
-- Liam (NLP + GenAI)
(3,  5, 'Expert'),
(3,  6, 'Expert'),
(3,  9, 'Expert'),
-- Mei Lin (CV)
(4,  7, 'Expert'),
(4,  8, 'Expert'),
-- Sanduni (GenAI)
(5,  9, 'Expert'),
(5, 10, 'Expert'),
-- Marcus (Data Analytics + ML)
(6, 11, 'Expert'),
(6, 12, 'Expert'),
(6,  1, 'Intermediate'),
-- Ravisha (ML + NLP)
(7,  1, 'Intermediate'),
(7,  5, 'Intermediate'),
-- Omar (DL + CV)
(8,  3, 'Intermediate'),
(8,  7, 'Beginner'),
-- Sofia (GenAI + Analytics)
(9,  9, 'Intermediate'),
(9, 11, 'Intermediate'),
-- Dinuka (ML + Analytics)
(10, 2, 'Beginner'),
(10,12, 'Intermediate'),
-- Elena (DL + NLP)
(11, 4, 'Expert'),
(11, 6, 'Intermediate'),
-- Thilina (CV + GenAI)
(12, 8, 'Intermediate'),
(12,10, 'Beginner');
GO

-- 6. AI_Services
INSERT INTO AI_Services (FreelancerID, SkillID, ServiceTitle, Description, BasePrice, DeliveryDays) VALUES
(1,  1, 'Customer Churn Prediction Model',         'End-to-end churn scoring pipeline with SHAP explainability and REST API.',          1800.00, 14),
(1,  2, 'Credit Risk Scoring with XGBoost',        'Feature engineering, hyperparameter tuning, and ROC-AUC evaluation report.',        2400.00, 18),
(2,  3, 'Custom PyTorch Model Architecture',       'Design, training, and ONNX export of custom deep neural networks.',                 5500.00, 28),
(3,  5, 'Multilingual Sentiment & NER Pipeline',   'Automated entity extraction and sentiment tagging for customer support logs.',      1450.00, 12),
(3,  6, 'Domain-Specific LLM Fine-Tuning',         'LoRA/QLoRA fine-tuning of open-weight transformer models on private datasets.',     6200.00, 30),
(4,  7, 'Real-Time YOLO Defect Detection',         'High-FPS object detection system for factory quality inspection cameras.',          3800.00, 21),
(4,  8, 'DICOM Medical Scan Segmentation',         'U-Net based radiology segmentation model with clinician review overlays.',          7500.00, 35),
(5,  9, 'Enterprise RAG Knowledge Assistant',      'Vector database indexing and citation-backed RAG chatbot for internal docs.',       2900.00, 16),
(5, 10, 'LLM Prompt Audit & Evaluation Suite',     'Automated hallucination benchmarking and prompt optimization for GPT/Claude.',       750.00,  7),
(6, 11, 'Executive Power BI & SQL Dashboard',      'Interactive KPI data model connected live to SQL Server warehouses.',                950.00, 10),
(6, 12, 'Retail Demand Time-Series Forecasting',   'Prophet and LightGBM weekly demand forecasts with safety-stock alerts.',            2100.00, 15),
(7,  5, 'Document Keyword & Topic Extractor',      'Lightweight NLP pipeline for tagging PDFs and support tickets.',                     650.00,  6);
GO

-- Verification
SELECT 'Admin_Staff'       AS TableName, COUNT(*) AS RecordCount FROM Admin_Staff
UNION ALL SELECT 'Freelancers',       COUNT(*) FROM Freelancers
UNION ALL SELECT 'Clients',           COUNT(*) FROM Clients
UNION ALL SELECT 'AI_Skills',         COUNT(*) FROM AI_Skills
UNION ALL SELECT 'Freelancer_Skills', COUNT(*) FROM Freelancer_Skills
UNION ALL SELECT 'AI_Services',       COUNT(*) FROM AI_Services;
GO