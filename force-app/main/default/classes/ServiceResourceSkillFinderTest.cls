@isTest
public class ServiceResourceSkillFinderTest {

    @TestSetup
    static void setupData() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];

        User SRUser1 = new User(
            FirstName = 'Test',
            LastName = 'User' + 'SR1' ,
            Alias = 'tusr' + 'SR1',
            Email = 'testuser' + 'SR1' + '@example.com',
            Username = 'testuser' + 'SR1' + '@example.com.test',
            ProfileId = p.Id,
            TimeZoneSidKey = 'Pacific/Auckland',
            LocaleSidKey = 'en_NZ',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        User SRUser2 = new User(
            FirstName = 'Test',
            LastName = 'User' + 'SR2' ,
            Alias = 'tusr' + 'SR2',
            Email = 'testuser' + 'SR2' + '@example.com',
            Username = 'testuser' + 'SR2' + '@example.com.test',
            ProfileId = p.Id,
            TimeZoneSidKey = 'Pacific/Auckland',
            LocaleSidKey = 'en_NZ',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        User SRUser3 = new User(
            FirstName = 'Test',
            LastName = 'User' + 'SR3' ,
            Alias = 'tusr' + 'SR3',
            Email = 'testuser' + 'SR3' + '@example.com',
            Username = 'testuser' + 'SR3' + '@example.com.test',
            ProfileId = p.Id,
            TimeZoneSidKey = 'Pacific/Auckland',
            LocaleSidKey = 'en_NZ',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert new List<User>{SRUser1, SRUser2, SRUser3};
        // Create Skills
        List<Skill> lstSkills = [SELECT Id, MasterLabel FROM Skill  Order By MasterLabel ASC Limit 10] ;

        // Create Service Resources
        ServiceResource res1 = new ServiceResource(IsActive = TRUE, Name = 'Resource 1', ResourceType='T', RelatedRecordId=SRUser1.Id);
        ServiceResource res2 = new ServiceResource(IsActive = TRUE, Name = 'Resource 2', ResourceType='T', RelatedRecordId=SRUser2.Id);
        ServiceResource res3 = new ServiceResource(IsActive = TRUE, Name = 'Resource 3', ResourceType='T', RelatedRecordId= SRUser3.Id);
        insert new List<ServiceResource>{res1, res2, res3};

        // Assign skills
        List<ServiceResourceSkill> srsList = new List<ServiceResourceSkill>{
            new ServiceResourceSkill(ServiceResourceId = res1.Id, SkillId = lstSkills[0].Id, EffectiveStartDate=System.TODAY()),
            new ServiceResourceSkill(ServiceResourceId = res1.Id, SkillId = lstSkills[1].Id, EffectiveStartDate=System.TODAY()),
            new ServiceResourceSkill(ServiceResourceId = res2.Id, SkillId = lstSkills[0].Id, EffectiveStartDate=System.TODAY()),
            new ServiceResourceSkill(ServiceResourceId = res2.Id, SkillId = lstSkills[1].Id, EffectiveStartDate=System.TODAY()),
            new ServiceResourceSkill(ServiceResourceId = res2.Id, SkillId = lstSkills[4].Id, EffectiveStartDate=System.TODAY()),
            new ServiceResourceSkill(ServiceResourceId = res3.Id, SkillId = lstSkills[5].Id, EffectiveStartDate=System.TODAY())
        };
        insert srsList;
    }

    @isTest
    static void testGetQualifiedServiceResources_Positive() {
        List<Skill> lstSkills = [SELECT Id, MasterLabel FROM Skill Order By MasterLabel ASC Limit 2 ];
        
        // Get Skill IDs
        List<Id> skillIds = new List<Id>();
        for (Skill sk : lstSkills) {
            skillIds.add(sk.Id);
        }

        List<List<Id>> inputWrapper = new List<List<Id>>{skillIds};

        Test.startTest();
        List<List<Id>> result = ServiceResourceSkillFinder.getQualifiedServiceResources(inputWrapper);
        Test.stopTest();

        System.assertEquals(1, result.size());
        System.assertEquals(2, result[0].size(), 'Two Service Resources should match');
    }

    @isTest
    static void testGetQualifiedServiceResources_EmptyInput() {
        List<List<Id>> result = ServiceResourceSkillFinder.getQualifiedServiceResources(new List<List<Id>>());
        System.assertEquals(0, result.size(), 'Should return empty list');

        result = ServiceResourceSkillFinder.getQualifiedServiceResources(null);
        System.assertEquals(0, result.size(), 'Should handle null input');
    }

    @isTest
    static void testGetQualifiedServiceResources_NoMatch() {
        List<Skill> lstSkills = [SELECT Id, MasterLabel FROM Skill Order By MasterLabel DESC Limit 2 ];
        
        // Get Skill IDs
        List<Id> skillIds = new List<Id>();
        for (Skill sk : lstSkills) {
            skillIds.add(sk.Id);
        }
        List<List<Id>> inputWrapper = new List<List<Id>>{ skillIds };

        List<List<Id>> result = ServiceResourceSkillFinder.getQualifiedServiceResources(inputWrapper);
        System.assertEquals(1, result.size());
        System.assertEquals(0, result[0].size(), 'No resources should match');
    }
}