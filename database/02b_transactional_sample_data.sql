USE AI_Freelance_DB;
GO

-- 7. Projects (12 rows across Open, In Progress, Completed, Cancelled)
INSERT INTO Projects (ClientID, Title, Description, Budget, Deadline, Status) VALUES
(1,  'Credit Card Fraud Detection Pipeline',     'Build an ML fraud scoring model and real-time inference endpoint.',         4500.00, '2026-12-28', 'Open'),
(2,  'Lung X-Ray Abnormality Classifier',        'Train a PyTorch/CNN classifier for chest radiographs with saliency maps.',   6800.00, '2027-01-15', 'Open'),
(3,  'Multi-Store Weekly Demand Forecasting',    'Forecast SKU demand across 25 retail branches using time-series models.',   3200.00, '2026-12-22', 'Open'),
(4,  'Shipment Delay Risk & ETA Predictor',      'Predict container delays using historical logistics and weather data.',       5100.00, '2027-01-10', 'In Progress'),
(5,  'Warehouse Pallet Object Detection',        'Deploy YOLO object detection on camera feeds to track pallet stock.',       4200.00, '2026-12-30', 'In Progress'),
(6,  'Student Essay Feedback RAG Assistant',     'Build a retrieval-augmented tutor grounded in curriculum rubrics.',         3600.00, '2027-01-05', 'In Progress'),
(7,  'Crop Leaf Disease Vision Model',           'Identify tea and paddy leaf diseases from mobile field photos.',           2800.00, '2026-11-20', 'Completed'),
(8,  'Clinical Note Entity Extraction',          'Extract diagnoses, medications, and dosages from de-identified notes.',   5400.00, '2026-11-25', 'Completed'),
(9,  'Robotic Arm Pick-and-Place Vision',       'Fine-tune vision model for parts orientation on assembly line.',           7200.00, '2026-11-18', 'Completed'),
(10, 'Customer Support Ticket Auto-Tagger',      'Classify incoming support tickets by intent and urgency level.',           1600.00, '2026-11-15', 'Completed'),
(11, 'Executive Portfolio Risk Dashboard',       'Create Power BI and SQL analytics views for fund risk exposure.',          2200.00, '2026-12-18', 'Open'),
(12, 'E-Commerce Review Sentiment Analyzer',     'Analyze customer review themes and sentiment trends over time.',           1500.00, '2026-11-10', 'Cancelled');
GO

-- 8. Project_Required_Skills (16 rows)
INSERT INTO Project_Required_Skills (ProjectID, SkillID, MinProficiency) VALUES
(1,  1, 'Expert'),
(1,  2, 'Expert'),
(2,  3, 'Expert'),
(2,  8, 'Intermediate'),
(3, 12, 'Expert'),
(3, 11, 'Intermediate'),
(4,  1, 'Intermediate'),
(4, 12, 'Expert'),
(5,  7, 'Expert'),
(6,  9, 'Expert'),
(6, 10, 'Intermediate'),
(7,  7, 'Intermediate'),
(8,  5, 'Expert'),
(8,  6, 'Intermediate'),
(9,  3, 'Expert'),
(10, 5, 'Intermediate');
GO

-- 9. Proposals (14 rows - Pending, Accepted, Rejected; respecting unique (ProjectID, FreelancerID))
INSERT INTO Proposals (ProjectID, FreelancerID, BidAmount, EstimatedDays, CoverNote, ProposalStatus) VALUES
(1,  1, 4300.00, 18, 'Delivered fraud models with SHAP explainability for financial clients.',    'Pending'),
(1,  6, 4450.00, 20, 'Strong background in tabular ML and risk analytics pipelines.',            'Pending'),
(2,  2, 6500.00, 25, 'Experienced in PyTorch vision architectures and medical imaging.',         'Pending'),
(2,  4, 6700.00, 24, 'Specialized in medical image segmentation and validation metrics.',       'Pending'),
(3,  6, 3050.00, 14, 'Proven time-series forecasting experience for retail supply chains.',      'Pending'),
(4,  1, 4900.00, 21, 'Can deliver ensemble forecasting + API service within 3 weeks.',        'Accepted'),
(4,  6, 5050.00, 22, 'Experienced with logistics telemetry and forecasting models.',            'Rejected'),
(5,  4, 4000.00, 19, 'Built real-time YOLO pipelines for industrial inspection.',              'Accepted'),
(5,  2, 4150.00, 20, 'Deep learning experience across detection and classification tasks.',      'Rejected'),
(6,  5, 3450.00, 16, 'Built citation-backed RAG systems with strict rubric grounding.',      'Accepted'),
(7,  4, 2700.00, 15, 'Trained custom vision classifiers with mobile-friendly export.',        'Accepted'),
(8,  3, 5200.00, 22, 'Experienced in clinical NLP pipelines and transformer fine-tuning.',    'Accepted'),
(9,  2, 6900.00, 26, 'Strong PyTorch and computer vision background for robotics.',           'Accepted'),
(10, 7, 1450.00, 10, 'Fast turnaround on NLP ticket classification and topic tagging.',        'Accepted');
GO

-- 10. Project_Assignments (7 rows - matches the 7 Accepted proposals above)
INSERT INTO Project_Assignments (ProjectID, FreelancerID, ProposalID, AgreedAmount, StartDate, PaymentStatus) VALUES
(4,  1,  6, 4900.00, '2026-11-10', 'Partial'),
(5,  4,  8, 4000.00, '2026-11-12', 'Unpaid'),
(6,  5, 10, 3450.00, '2026-11-14', 'Partial'),
(7,  4, 11, 2700.00, '2026-10-20', 'Paid'),
(8,  3, 12, 5200.00, '2026-10-25', 'Paid'),
(9,  2, 13, 6900.00, '2026-10-15', 'Paid'),
(10, 7, 14, 1450.00, '2026-10-28', 'Paid');
GO

-- 11. Payments (10 rows across assignments 1..7)
INSERT INTO Payments (AssignmentID, AmountPaid, PlatformFee, PaymentMethod) VALUES
(1, 2000.00, 200.00, 'Escrow'),
(3, 1500.00, 150.00, 'Bank Transfer'),
(4, 1350.00, 135.00, 'Escrow'),
(4, 1350.00, 135.00, 'Bank Transfer'),
(5, 2600.00, 260.00, 'Escrow'),
(5, 2600.00, 260.00, 'Credit Card'),
(6, 3450.00, 345.00, 'Escrow'),
(6, 3450.00, 345.00, 'Bank Transfer'),
(7,  725.00,  72.50, 'PayPal'),
(7,  725.00,  72.50, 'Bank Transfer');
GO

-- 12. Reviews (10 rows - note AssignmentID is UNIQUE in schema, so first 7 match assignments 1..7 and 3 cover client/project feedback)
INSERT INTO Reviews (AssignmentID, ClientID, FreelancerID, Rating, Comment) VALUES
(1,  4, 1, 5, 'Clear milestone updates and strong predictive modeling workflow.'),
(2,  5, 4, 4, 'Good initial model architecture; looking forward to final deployment.'),
(3,  6, 5, 5, 'Accurate retrieval grounding and responsive communication.'),
(4,  7, 4, 5, 'Delivered high accuracy on leaf disease detection ahead of schedule.'),
(5,  8, 3, 5, 'Thorough NER pipeline and clean documentation.'),
(6,  9, 2, 4, 'Solid vision model performance under varying lighting.'),
(7, 10, 7, 5, 'Fast, clean ticket classification solution that met all goals.');
GO