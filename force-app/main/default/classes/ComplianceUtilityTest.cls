@isTest
private class ComplianceUtilityTest {
    
    @TestSetup
    static void setupTestData() {
        // Create Business Unit Account
        Account businessUnit = new Account(Name = 'JKFM', Type = 'Business Unit');
        insert businessUnit;
        
        // Create Client Account with Type = 'Client' and Site_Induction__c = true
        Account clientAcc = new Account(
            Name = 'Test Client Account',
            Type = 'Client',
            Site_Induction__c = true,
            Primary_Ownership__c = businessUnit.Id
        );
        insert clientAcc;
        
        // Create Contractor Account with Type = 'Contractor' and Yes/No fields (only VIC)
        Account contractorAcc = new Account(
            Name = 'Test Contractor Account',
            Type = 'Contractor',
            Workers_in_Victoria__c = 'Yes',
            Workers_in_New_South_Wales__c = 'No',
            Primary_Ownership__c = businessUnit.Id
        );
        insert contractorAcc;
        
        // Query existing User with JK Contractor Plus Login User Profile
        User portalUser;
        try {
            portalUser = [SELECT Id FROM User WHERE Profile.Name = 'JK Contractor Plus Login User' AND IsActive = true LIMIT 1];
        } catch (QueryException e) {
            System.assert(false, 'No active user found with JK Contractor Plus Login User profile. Ensure at least one active user exists with this profile.');
        }
        
        // Create WorkOrder linked to Client Account
        WorkOrder wo = new WorkOrder(AccountId = clientAcc.Id);
        insert wo;
        
        // Create ServiceResource linked to Contractor Account
        ServiceResource serviceResource = new ServiceResource(
            Name = 'Test Resource',
            AccountId = contractorAcc.Id,
            IsActive = true,
            RelatedRecordId = portalUser.Id
        );
        insert serviceResource;
        
        // Create Site_Induction__c record linking ServiceResource and Client Account
        Site_Induction__c siteInduction = new Site_Induction__c(
            Client__c = clientAcc.Id,
            Service_Resource__c = serviceResource.Id
        );
        insert siteInduction;
        
        // Query existing Skills
        List<Skill> skills = [
            SELECT Id, MasterLabel
            FROM Skill
            WHERE MasterLabel IN ('Plumbing Services', 'NSW Workers Compensation Insurance Certificate', 'Site Induction')
        ];
        System.assertEquals(3, skills.size(), 'Required Skill records not found. Ensure skills exist: Plumbing Services, NSW Workers Compensation Insurance Certificate, Site Induction.');
        
        // Check for existing SkillRequirement records and create only if not present
        Set<Id> existingSkillIds = new Set<Id>();
        for (SkillRequirement sr : [SELECT SkillId FROM SkillRequirement WHERE RelatedRecordId = :wo.Id]) {
            existingSkillIds.add(sr.SkillId);
        }
        
        List<SkillRequirement> skillRequirements = new List<SkillRequirement>();
        for (Skill skill : skills) {
            if (!existingSkillIds.contains(skill.Id)) {
                if (skill.MasterLabel == 'Plumbing Services') {
                    skillRequirements.add(new SkillRequirement(
                        RelatedRecordId = wo.Id,
                        SkillId = skill.Id,
                        Skills_Type__c = 'Required'
                    ));
                } else if (skill.MasterLabel == 'NSW Workers Compensation Insurance Certificate') {
                    skillRequirements.add(new SkillRequirement(
                        RelatedRecordId = wo.Id,
                        SkillId = skill.Id,
                        Skills_Type__c = 'Preferred',
                        Work_Order_State__c = 'NSW',
                        Is_Worker_Compensation_Certificate__c = true
                    ));
                } else if (skill.MasterLabel == 'Site Induction') {
                    skillRequirements.add(new SkillRequirement(
                        RelatedRecordId = wo.Id,
                        SkillId = skill.Id,
                        Skills_Type__c = 'Preferred'
                    ));
                }
            }
        }
        if (!skillRequirements.isEmpty()) {
            insert skillRequirements;
        }
        
        // Create ServiceResourceSkill records for Plumbing Services and Site Induction
        List<ServiceResourceSkill> resourceSkills = new List<ServiceResourceSkill>();
        for (Skill skill : skills) {
            if (skill.MasterLabel == 'Plumbing Services' || skill.MasterLabel == 'Site Induction') {
                resourceSkills.add(new ServiceResourceSkill(
                    ServiceResourceId = serviceResource.Id,
                    SkillId = skill.Id,
                    EffectiveStartDate = System.now().addDays(-10),
                    EffectiveEndDate = System.now().addDays(10)
                ));
            }
        }
        insert resourceSkills;
        
        // Link Site Induction skill to Site_Induction__c
        ServiceResourceSkill siteInductionSkill = [SELECT Id FROM ServiceResourceSkill WHERE ServiceResourceId = :serviceResource.Id AND Skill.MasterLabel = 'Site Induction' LIMIT 1];
        siteInductionSkill.Site_Induction__c = siteInduction.Id;
        update siteInductionSkill;
    }
    
    @isTest
    static void testComplianceCheckWithSiteInduction() {
        ServiceResource sr = [SELECT Id, AccountId FROM ServiceResource WHERE Name = 'Test Resource' LIMIT 1];
        WorkOrder wo = [SELECT Id, AccountId, Account.Site_Induction__c FROM WorkOrder LIMIT 1];
        List<SkillRequirement> skillRequirements = [
            SELECT SkillId, Skills_Type__c, Work_Order_State__c, Is_Worker_Compensation_Certificate__c 
            FROM SkillRequirement 
            WHERE RelatedRecordId = :wo.Id
        ];
        List<ServiceResourceSkill> resourceSkills = [
            SELECT ServiceResourceId, SkillId, EffectiveStartDate, EffectiveEndDate 
            FROM ServiceResourceSkill 
            WHERE ServiceResourceId = :sr.Id
        ];
        List<Skill> skills = [
            SELECT Id, MasterLabel 
            FROM Skill 
            WHERE MasterLabel IN ('Plumbing Services', 'NSW Workers Compensation Insurance Certificate', 'Site Induction')
        ];
        
        System.debug('SkillRequirements: ' + JSON.serialize(skillRequirements));
        System.debug('ResourceSkills: ' + JSON.serialize(resourceSkills));
        
        Test.startTest();
        ComplianceUtility.ComplianceResult result = ComplianceUtility.checkCompliance(
            sr.Id,
            'NSW',
            'VIC',
            skillRequirements,
            resourceSkills,
            skills,
            wo.AccountId,
            wo.Account.Site_Induction__c
        );
        Test.stopTest();
        
        System.debug('ComplianceResult: Message=' + result.complianceMessage + ', Status=' + result.complianceStatus);
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals(null, result.complianceMessage, 'Compliance message should not be null');
        System.assertEquals('Green', result.complianceStatus, 'Compliance status should be Green when no NSW employees');
    }
    
    @isTest
    static void testMissingSiteInduction() {
        ServiceResource sr = [SELECT Id, AccountId FROM ServiceResource WHERE Name = 'Test Resource' LIMIT 1];
        WorkOrder wo = [SELECT Id, AccountId, Account.Site_Induction__c FROM WorkOrder LIMIT 1];
        Site_Induction__c siteInduction = [SELECT Id FROM Site_Induction__c WHERE Client__c = :wo.AccountId AND Service_Resource__c = :sr.Id LIMIT 1];
        List<SkillRequirement> skillRequirements = [
            SELECT SkillId, Skills_Type__c, Work_Order_State__c, Is_Worker_Compensation_Certificate__c 
            FROM SkillRequirement 
            WHERE RelatedRecordId = :wo.Id
        ];
        List<ServiceResourceSkill> resourceSkills = [
            SELECT ServiceResourceId, SkillId, EffectiveStartDate, EffectiveEndDate 
            FROM ServiceResourceSkill 
            WHERE ServiceResourceId = :sr.Id
        ];
        List<Skill> skills = [
            SELECT Id, MasterLabel 
            FROM Skill 
            WHERE MasterLabel IN ('Plumbing Services', 'NSW Workers Compensation Insurance Certificate', 'Site Induction')
        ];
        
        // Delete ServiceResourceSkill records linked to Site_Induction__c
        delete [SELECT Id FROM ServiceResourceSkill WHERE Site_Induction__c = :siteInduction.Id];
        
        // Delete Site_Induction__c record to simulate missing induction
        delete [SELECT Id FROM Site_Induction__c WHERE Client__c = :wo.AccountId AND Service_Resource__c = :sr.Id];
        
        Test.startTest();
        ComplianceUtility.ComplianceResult result = ComplianceUtility.checkCompliance(
            sr.Id,
            'NSW',
            'VIC',
            skillRequirements,
            resourceSkills,
            skills,
            wo.AccountId,
            wo.Account.Site_Induction__c
        );
        Test.stopTest();
        
        System.debug('ComplianceResult (Missing Site Induction): Message=' + result.complianceMessage + ', Status=' + result.complianceStatus);
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals(null, result.complianceMessage, 'Compliance message should not be null');
        System.assertEquals('Red', result.complianceStatus, 'Status should be Red');
    }
    
    @isTest
    static void testInvalidInputs() {
        Test.startTest();
        ComplianceUtility.ComplianceResult result = ComplianceUtility.checkCompliance(
            null,
            'NSW',
            'VIC',
            new List<SkillRequirement>(),
            new List<ServiceResourceSkill>(),
            new List<Skill>(),
            null,
            false
        );
        Test.stopTest();
        
        System.debug('ComplianceResult (Invalid Inputs): Message=' + result.complianceMessage + ', Status=' + result.complianceStatus);
        System.assertEquals('Invalid input: ServiceResourceId or SkillRequirements missing', result.complianceMessage, 'Should report invalid input');
        System.assertEquals('Red', result.complianceStatus, 'Status should be Red');
    }
}