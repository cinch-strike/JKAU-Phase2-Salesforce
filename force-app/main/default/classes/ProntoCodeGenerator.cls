/**
 * @description Generates automatic Pronto customer codes using warehouse mapping and sequential numbering
 * @author Jani King P1 Development Team
 * @date 2025-08-21
 */
public with sharing class ProntoCodeGenerator {
    
    /**
     * @description Main method to generate a Pronto customer code for an Account
     * @param accountId The Salesforce Account ID
     * @return Generated Pronto customer code (e.g., "2000CL500123")
     */
    public static String generateProntoCode(Id accountId) {
        try {
            // Get Account details
            Account acc = getAccountDetails(accountId);
            
            // Get warehouse code from business unit account
            String warehouseCode = getWarehouseCodeFromBusinessUnit(acc);
            
            // Get account type code
            String accountTypeCode = getAccountTypeCode(acc.Type);
            
            // Get next sequence number for this warehouse
            Integer sequenceNumber = getNextSequence(warehouseCode);
            
            // Generate the complete Pronto code: WarehouseCode + AccountType + 6DigitSequence
            String prontoCode = warehouseCode + accountTypeCode + String.valueOf(sequenceNumber).leftPad(6, '0');
            
            System.debug('Generated Pronto Code: ' + prontoCode + ' for Account: ' + acc.Name + ' (Type: ' + acc.Type + ')');
            return prontoCode;
            
        } catch (Exception e) {
            System.debug('Error generating Pronto code: ' + e.getMessage());
            throw new ProntoCodeException('Failed to generate Pronto code: ' + e.getMessage());
        }
    }
    
    /**
     * @description Invocable method for Flow usage
     * @param requests List of account IDs to generate codes for
     * @return List of generated Pronto codes
     */
    @InvocableMethod(label='Generate Pronto Code' description='Generates automatic Pronto customer code for Account')
    public static List<String> generateProntoCodesForFlow(List<ProntoCodeRequest> requests) {
        List<String> results = new List<String>();
        
        for (ProntoCodeRequest request : requests) {
            String prontoCode = generateProntoCode(request.accountId);
            results.add(prontoCode);
        }
        
        return results;
    }
    
    /**
     * @description Get Account details needed for code generation
     * @param accountId The Account ID
     * @return Account record with Business_Unit__c and Type fields
     */
    private static Account getAccountDetails(Id accountId) {
        List<Account> accounts = [
            SELECT Id, Name, Business_Unit__c, Business_Unit__r.Warehouse_Code__c, Type, Pronto_Code__c
            FROM Account 
            WHERE Id = :accountId 
            LIMIT 1
        ];
        
        if (accounts.isEmpty()) {
            throw new ProntoCodeException('Account not found: ' + accountId);
        }
        
        Account acc = accounts[0];
        
        // Check if account already has a Pronto code
        if (String.isNotBlank(acc.Pronto_Code__c)) {
            throw new ProntoCodeException('Account already has Pronto code: ' + acc.Pronto_Code__c);
        }
        
        if (acc.Business_Unit__c == null) {
            throw new ProntoCodeException('Account Business Unit is required for code generation');
        }
        
        if (String.isBlank(acc.Type)) {
            throw new ProntoCodeException('Account Type is required for code generation');
        }
        
        return acc;
    }
    
    /**
     * @description Get warehouse code from Business Unit Account
     * @param account The Account record with Business Unit lookup populated
     * @return Warehouse code from the Business Unit Account
     */
    private static String getWarehouseCodeFromBusinessUnit(Account account) {
        // First try to get warehouse code directly from Business Unit Account
        if (String.isNotBlank(account.Business_Unit__r.Warehouse_Code__c)) {
            System.debug('Using warehouse code from Business Unit: ' + account.Business_Unit__r.Warehouse_Code__c);
            return account.Business_Unit__r.Warehouse_Code__c;
        }
        
        // Fallback: Get Business Unit Account name and try to map it
        if (account.Business_Unit__c != null) {
            List<Account> businessUnits = [
                SELECT Name, Warehouse_Code__c 
                FROM Account 
                WHERE Id = :account.Business_Unit__c 
                LIMIT 1
            ];
            
            if (!businessUnits.isEmpty()) {
                if (String.isNotBlank(businessUnits[0].Warehouse_Code__c)) {
                    return businessUnits[0].Warehouse_Code__c;
                }
                
                // Try to map Business Unit name to warehouse codes
                String businessUnitName = businessUnits[0].Name;
                System.debug('Business Unit Name: ' + businessUnitName);
                
                // Handle special case for JKFM
                if (businessUnitName.containsIgnoreCase('JKFM')) {
                    System.debug('JKFM Business Unit detected, using warehouse code 15');
                    return '15';
                }
            }
        }
        
        // Ultimate fallback - use Head Office
        System.debug('No warehouse code found, using Head Office default (1000)');
        return '1000';
    }
    
    /**
     * @description Map Account Type to Pronto account type code
     * @param accountType The Account's Type value
     * @return Account type code (CL for Client, FZ for Franchise)
     */
    private static String getAccountTypeCode(String accountType) {
        switch on accountType {
            when 'Client', 'Client Site' {
                return 'CL';
            }
            when 'Franchise' {
                return 'FZ';
            }
            when else {
                // Default to CL for any other type
                System.debug('Unknown Account Type: ' + accountType + ', defaulting to CL');
                return 'CL';
            }
        }
    }
    
    /**
     * @description Get next sequence number for the specified warehouse
     * @param warehouseCode The warehouse code (e.g., "1000")
     * @return Next sequential number starting from 500000
     */
    private static Integer getNextSequence(String warehouseCode) {
        // Try to get existing sequence record
        List<Pronto_Sequence__c> sequences = [
            SELECT Current_Sequence__c
            FROM Pronto_Sequence__c
            WHERE Warehouse_Code__c = :warehouseCode
            LIMIT 1
        ];
        
        Integer nextSequence;
        
        if (sequences.isEmpty()) {
            // Create new sequence starting at 500000
            nextSequence = 500000;
            Pronto_Sequence__c newSequence = new Pronto_Sequence__c(
                Warehouse_Code__c = warehouseCode,
                Current_Sequence__c = nextSequence,
                Last_Updated__c = System.now()
            );
            insert newSequence;
        } else {
            // Increment existing sequence
            nextSequence = Integer.valueOf(sequences[0].Current_Sequence__c) + 1;
            sequences[0].Current_Sequence__c = nextSequence;
            sequences[0].Last_Updated__c = System.now();
            update sequences[0];
        }
        
        return nextSequence;
    }
    
    /**
     * @description Input wrapper for Invocable method
     */
    public class ProntoCodeRequest {
        @InvocableVariable(required=true)
        public Id accountId;
    }
    
    /**
     * @description Custom exception for Pronto code generation errors
     */
    public class ProntoCodeException extends Exception {}
}