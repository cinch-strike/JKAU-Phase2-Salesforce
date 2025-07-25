/**
 * @description Test class for PostSandboxRefreshUtility
 * @author Donnie Banez
 * @date 2025-07-12
 */
@isTest
private class PostSandboxRefreshUtilityTest {
    
    @TestSetup
    static void setupTestData() {
        // Create test Business Unit Account for Primary_Ownership
        Account businessUnit = new Account(
            Name = 'Test Business Unit',
            Type = 'Business Unit'
        );
        insert businessUnit;
        
        // Create test Contacts with various email scenarios
        List<Contact> contacts = new List<Contact>();
        
        // Contact with valid email
        contacts.add(new Contact(
            FirstName = 'Test',
            LastName = 'Contact1',
            Email = 'test.contact1@example.com'
        ));
        
        // Contact with no email
        contacts.add(new Contact(
            FirstName = 'No',
            LastName = 'Email'
        ));
        
        insert contacts;
        
        // Create test Leads with various email scenarios
        List<Lead> leads = new List<Lead>();
        
        // Lead with valid email
        leads.add(new Lead(
            FirstName = 'Test',
            LastName = 'Lead1',
            Company = 'Test Company 1',
            Email = 'test.lead1@example.com',
            Primary_Ownership__c = businessUnit.Id,
            LeadSource = 'Web'
        ));
        
        // Lead with no email
        leads.add(new Lead(
            FirstName = 'No',
            LastName = 'Email',
            Company = 'No Email Company',
            Primary_Ownership__c = businessUnit.Id,
            LeadSource = 'Web'
        ));
        
        insert leads;
        
        // Create test Cases with various SuppliedEmail scenarios
        List<Case> cases = new List<Case>();
        
        // Case with valid SuppliedEmail
        cases.add(new Case(
            Subject = 'Test Case 1',
            SuppliedEmail = 'test.case1@example.com',
            Status = 'New'
        ));
        
        // Case with no SuppliedEmail
        cases.add(new Case(
            Subject = 'No Email Case',
            Status = 'New'
        ));
        
        insert cases;
    }
    
    @isTest
    static void testInvalidateContactEmails() {
        Test.startTest();
        
        // Run the contact email invalidation - should complete without errors
        PostSandboxRefreshUtility.invalidateContactEmails();
        
        Test.stopTest();
        
        // Verify our test contact email was invalidated
        List<Contact> testContacts = [
            SELECT Email 
            FROM Contact 
            WHERE FirstName = 'Test' AND LastName = 'Contact1'
        ];
        
        System.assertEquals(1, testContacts.size(), 'Should find our test contact');
        System.assert(testContacts[0].Email.endsWith('.invalid'), 'Test contact email should be invalidated');
    }
    
    @isTest
    static void testInvalidateLeadEmails() {
        Test.startTest();
        
        // Run the lead email invalidation - should complete without errors
        PostSandboxRefreshUtility.invalidateLeadEmails();
        
        Test.stopTest();
        
        // Verify our test lead email was invalidated
        List<Lead> testLeads = [
            SELECT Email 
            FROM Lead 
            WHERE FirstName = 'Test' AND LastName = 'Lead1'
        ];
        
        System.assertEquals(1, testLeads.size(), 'Should find our test lead');
        System.assert(testLeads[0].Email.endsWith('.invalid'), 'Test lead email should be invalidated');
    }
    
    @isTest
    static void testInvalidateCaseSuppliedEmails() {
        Test.startTest();
        
        // Run the case SuppliedEmail invalidation - should complete without errors
        PostSandboxRefreshUtility.invalidateCaseSuppliedEmails();
        
        Test.stopTest();
        
        // Verify our test case SuppliedEmail was invalidated
        List<Case> testCases = [
            SELECT SuppliedEmail 
            FROM Case 
            WHERE Subject = 'Test Case 1'
        ];
        
        System.assertEquals(1, testCases.size(), 'Should find our test case');
        System.assert(testCases[0].SuppliedEmail.endsWith('.invalid'), 'Test case SuppliedEmail should be invalidated');
    }
    
    @isTest
    static void testExecuteAll() {
        Test.startTest();
        
        // Run all operations - should complete without errors
        PostSandboxRefreshUtility.executeAll();
        
        Test.stopTest();
        
        // Verify our test records were invalidated
        Contact testContact = [SELECT Email FROM Contact WHERE FirstName = 'Test' AND LastName = 'Contact1'];
        Lead testLead = [SELECT Email FROM Lead WHERE FirstName = 'Test' AND LastName = 'Lead1'];
        Case testCase = [SELECT SuppliedEmail FROM Case WHERE Subject = 'Test Case 1'];
        
        System.assert(testContact.Email.endsWith('.invalid'), 'Contact email should be invalidated');
        System.assert(testLead.Email.endsWith('.invalid'), 'Lead email should be invalidated');
        System.assert(testCase.SuppliedEmail.endsWith('.invalid'), 'Case SuppliedEmail should be invalidated');
    }
    
    @isTest
    static void testGetSummary() {
        Test.startTest();
        
        // Get summary - should complete without errors
        Map<String, Integer> summary = PostSandboxRefreshUtility.getSummary();
        
        Test.stopTest();
        
        // Verify summary contains expected keys
        System.assert(summary.containsKey('Contacts'), 'Summary should contain Contacts key');
        System.assert(summary.containsKey('Leads'), 'Summary should contain Leads key');
        System.assert(summary.containsKey('Cases'), 'Summary should contain Cases key');
        System.assert(summary.containsKey('Total'), 'Summary should contain Total key');
        
        // Verify no errors occurred
        System.assert(!summary.containsKey('Error'), 'Summary should not contain Error key');
    }
    
    @isTest
    static void testDoubleInvalidation() {
        Test.startTest();
        
        // Run invalidation twice to ensure no double .invalid suffix
        PostSandboxRefreshUtility.invalidateContactEmails();
        PostSandboxRefreshUtility.invalidateContactEmails(); // Run again
        
        Test.stopTest();
        
        // Verify no double .invalid suffix on our test contact
        Contact testContact = [SELECT Email FROM Contact WHERE FirstName = 'Test' AND LastName = 'Contact1'];
        
        System.assert(testContact.Email.endsWith('.invalid'), 'Email should end with .invalid');
        System.assert(!testContact.Email.contains('.invalid.invalid'), 'Email should not contain double .invalid');
    }
    
    @isTest
    static void testNoDataScenario() {
        // Delete all test data to test scenario with no records
        delete [SELECT Id FROM Contact];
        delete [SELECT Id FROM Lead];
        delete [SELECT Id FROM Case];
        
        Test.startTest();
        
        // Should complete without errors even with no data
        PostSandboxRefreshUtility.executeAll();
        
        Map<String, Integer> summary = PostSandboxRefreshUtility.getSummary();
        
        Test.stopTest();
        
        // Verify no errors occurred
        System.assert(!summary.containsKey('Error'), 'Should not have errors with no data');
        System.assertNotEquals(null, summary.get('Total'), 'Total should not be null');
    }
    
    @isTest
    static void testSandboxPostCopyInterface() {
        Test.startTest();
        
        // Test the SandboxPostCopy interface implementation
        // Use Test.testSandboxPostCopyScript() to simulate sandbox post-copy execution
        String mockSandboxId = UserInfo.getOrganizationId().substring(0, 15) + 'EAA';
        Test.testSandboxPostCopyScript(
            new PostSandboxRefreshUtility(), 
            UserInfo.getOrganizationId(),
            mockSandboxId, // Generate mock sandbox ID
            'TestSandbox',
            true // Run as Automated Process user
        );
        
        Test.stopTest();
        
        // Verify our test records were invalidated by the SandboxPostCopy execution
        Contact testContact = [SELECT Email FROM Contact WHERE FirstName = 'Test' AND LastName = 'Contact1'];
        Lead testLead = [SELECT Email FROM Lead WHERE FirstName = 'Test' AND LastName = 'Lead1'];
        Case testCase = [SELECT SuppliedEmail FROM Case WHERE Subject = 'Test Case 1'];
        
        System.assert(testContact.Email.endsWith('.invalid'), 'Contact email should be invalidated via SandboxPostCopy');
        System.assert(testLead.Email.endsWith('.invalid'), 'Lead email should be invalidated via SandboxPostCopy');
        System.assert(testCase.SuppliedEmail.endsWith('.invalid'), 'Case SuppliedEmail should be invalidated via SandboxPostCopy');
    }
}