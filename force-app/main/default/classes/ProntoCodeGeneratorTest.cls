/**
 * @description Test class for ProntoCodeGenerator
 * @author Jani King P1 Development Team
 * @date 2025-08-21
 */
@IsTest
public class ProntoCodeGeneratorTest {
    
    @TestSetup
    static void setupTestData() {
        // Create Business Unit Account first
        Account businessUnit = new Account(
            Name = 'NSW Business Unit',
            Type = 'Business Unit',
            Warehouse_Code__c = '2000'
        );
        insert businessUnit;
        
        // Create test Client Account
        Account testClientAccount = new Account(
            Name = 'Test Client Account',
            Business_Unit__c = businessUnit.Id,
            Type = 'Client',
            Primary_Ownership__c = businessUnit.Id
        );
        insert testClientAccount;
        
        // Create test Franchise Account
        Account testFranchiseAccount = new Account(
            Name = 'Test Franchise Account',
            Business_Unit__c = businessUnit.Id,
            Type = 'Franchise',
            Primary_Ownership__c = businessUnit.Id
        );
        insert testFranchiseAccount;
        
        // Create sequence record for testing
        Pronto_Sequence__c testSequence = new Pronto_Sequence__c(
            Warehouse_Code__c = '2000',
            Current_Sequence__c = 500010,
            Last_Updated__c = System.now()
        );
        insert testSequence;
    }
    
    @IsTest
    static void testGenerateProntoCode_Success() {
        // Get test client account
        Account testAccount = [SELECT Id, Business_Unit__c, Type FROM Account WHERE Type = 'Client' LIMIT 1];
        
        Test.startTest();
        String prontoCode = ProntoCodeGenerator.generateProntoCode(testAccount.Id);
        Test.stopTest();
        
        // Verify code format (warehouse code + account type + 6-digit sequence)
        System.assertEquals(12, prontoCode.length(), 'Pronto code should be 12 characters');
        System.assert(prontoCode.startsWith('2000CL'), 'Code should start with NSW warehouse code + CL');
        System.assertEquals('2000CL500011', prontoCode, 'Expected incremented sequence number');
        
        // Verify sequence was updated
        Pronto_Sequence__c updatedSequence = [
            SELECT Current_Sequence__c 
            FROM Pronto_Sequence__c 
            WHERE Warehouse_Code__c = '2000'
        ];
        System.assertEquals(500011, updatedSequence.Current_Sequence__c, 'Sequence should be incremented');
    }
    
    @IsTest
    static void testGenerateProntoCode_NewWarehouse() {
        // Create Victoria Business Unit Account
        Account vicBusinessUnit = new Account(
            Name = 'VIC Business Unit',
            Type = 'Business Unit',
            Warehouse_Code__c = '3000'
        );
        insert vicBusinessUnit;
        
        // Create account with Victoria business unit
        Account testAccount = new Account(
            Name = 'Victoria Customer',
            Business_Unit__c = vicBusinessUnit.Id,
            Type = 'Client',
            Primary_Ownership__c = vicBusinessUnit.Id
        );
        insert testAccount;
        
        Test.startTest();
        String prontoCode = ProntoCodeGenerator.generateProntoCode(testAccount.Id);
        Test.stopTest();
        
        // Should create new sequence starting at 500000
        System.assertEquals('3000CL500000', prontoCode, 'Should use Victoria warehouse code with starting sequence');
        
        // Verify new sequence record was created
        List<Pronto_Sequence__c> sequences = [
            SELECT Current_Sequence__c 
            FROM Pronto_Sequence__c 
            WHERE Warehouse_Code__c = '3000'
        ];
        System.assertEquals(1, sequences.size(), 'New sequence record should be created');
        System.assertEquals(500000, sequences[0].Current_Sequence__c, 'Should start at 500000');
    }
    
    @IsTest
    static void testGenerateProntoCode_FranchiseAccount() {
        // Get test franchise account - now generates code regardless of type
        Account testAccount = [SELECT Id FROM Account WHERE Type = 'Franchise' LIMIT 1];
        
        Test.startTest();
        String prontoCode = ProntoCodeGenerator.generateProntoCode(testAccount.Id);
        Test.stopTest();
        
        // Should generate FZ code for Franchise accounts
        System.assertEquals(12, prontoCode.length(), 'Pronto code should be 12 characters');
        System.assert(prontoCode.contains('FZ'), 'Code should contain FZ for Franchise type');
        System.debug('Generated Franchise Code: ' + prontoCode);
    }
    
    @IsTest
    static void testGenerateProntoCode_DefaultWarehouse() {
        // Create account with unmapped business unit
        Account testAccount = new Account(
            Name = 'Unknown Location Customer',
            Business_Unit__c = 'Unknown Location',
            Type = 'Client'
        );
        insert testAccount;
        
        Test.startTest();
        String prontoCode = ProntoCodeGenerator.generateProntoCode(testAccount.Id);
        Test.stopTest();
        
        // Should use default Head Office warehouse with CL type
        System.assert(prontoCode.startsWith('1000CL'), 'Should default to Head Office warehouse 1000 with CL type');
    }
    
    @IsTest
    static void testGenerateProntoCode_AccountNotFound() {
        // Use fake account ID
        Id fakeAccountId = Account.SObjectType.getDescribe().getKeyPrefix() + '000000000000';
        
        Test.startTest();
        try {
            ProntoCodeGenerator.generateProntoCode(fakeAccountId);
            System.assert(false, 'Should throw exception for non-existent account');
        } catch (ProntoCodeGenerator.ProntoCodeException e) {
            System.assert(e.getMessage().contains('Account not found'), 'Should indicate account not found');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testGenerateProntoCode_ExistingProntoCode() {
        // Get test account and set existing Pronto code
        Account testAccount = [SELECT Id FROM Account WHERE Type = 'Client' LIMIT 1];
        testAccount.Pronto_Code__c = '1000CL123456';
        update testAccount;
        
        Test.startTest();
        try {
            ProntoCodeGenerator.generateProntoCode(testAccount.Id);
            System.assert(false, 'Should throw exception for account with existing code');
        } catch (ProntoCodeGenerator.ProntoCodeException e) {
            System.assert(e.getMessage().contains('already has Pronto code'), 'Should indicate existing code');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testGenerateProntoCode_MissingBusinessUnit() {
        // Create account without business unit
        Account testAccount = new Account(
            Name = 'Account No Business Unit',
            Type = 'Client'
        );
        insert testAccount;
        
        Test.startTest();
        try {
            ProntoCodeGenerator.generateProntoCode(testAccount.Id);
            System.assert(false, 'Should throw exception for missing business unit');
        } catch (ProntoCodeGenerator.ProntoCodeException e) {
            System.assert(e.getMessage().contains('Business Unit is required'), 'Should indicate missing business unit');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testGenerateProntoCode_MissingAccountType() {
        // Create account without account type
        Account testAccount = new Account(
            Name = 'Account No Type',
            Business_Unit__c = 'New South Wales'
        );
        insert testAccount;
        
        Test.startTest();
        try {
            ProntoCodeGenerator.generateProntoCode(testAccount.Id);
            System.assert(false, 'Should throw exception for missing account type');
        } catch (ProntoCodeGenerator.ProntoCodeException e) {
            System.assert(e.getMessage().contains('Account Type is required'), 'Should indicate missing account type');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testGenerateProntoCodesForFlow() {
        // Test the Flow invocable method
        Account testAccount = [SELECT Id FROM Account WHERE Type = 'Client' LIMIT 1];
        
        List<ProntoCodeGenerator.ProntoCodeRequest> requests = new List<ProntoCodeGenerator.ProntoCodeRequest>();
        ProntoCodeGenerator.ProntoCodeRequest request = new ProntoCodeGenerator.ProntoCodeRequest();
        request.accountId = testAccount.Id;
        requests.add(request);
        
        Test.startTest();
        List<String> results = ProntoCodeGenerator.generateProntoCodesForFlow(requests);
        Test.stopTest();
        
        System.assertEquals(1, results.size(), 'Should return one result');
        System.assertEquals(12, results[0].length(), 'Generated code should be 12 characters');
        System.assert(results[0].startsWith('2000CL'), 'Should use NSW warehouse code with CL type');
    }
    
    @IsTest
    static void testPartialBusinessUnitMatching() {
        // Create account with partial business unit match
        Account testAccount = new Account(
            Name = 'QLD Customer',
            Business_Unit__c = 'QLD', // Should match "Queensland"
            Type = 'Client'
        );
        insert testAccount;
        
        Test.startTest();
        String prontoCode = ProntoCodeGenerator.generateProntoCode(testAccount.Id);
        Test.stopTest();
        
        // Should match Queensland warehouse with CL type
        System.assert(prontoCode.startsWith('4000CL'), 'Should match Queensland warehouse code 4000 with CL type');
    }
    
    @IsTest
    static void testAccountTypeMapping() {
        // Test Client Site account type
        Account clientSiteAccount = new Account(
            Name = 'Client Site Account',
            Business_Unit__c = 'New South Wales',
            Type = 'Client Site'
        );
        insert clientSiteAccount;
        
        Test.startTest();
        String prontoCode = ProntoCodeGenerator.generateProntoCode(clientSiteAccount.Id);
        Test.stopTest();
        
        // Should use CL for Client Site
        System.assert(prontoCode.contains('CL'), 'Client Site should map to CL type code');
        System.assert(prontoCode.startsWith('2000CL'), 'Should use NSW warehouse with CL type');
    }
}