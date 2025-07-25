/**
 * @description Post Sandbox Refresh utility class to invalidate email addresses
 * @author Donnie Banez
 * @date 2025-07-12
 * 
 * This class automatically runs after sandbox refresh to:
 * - Invalidate Contact email addresses
 * - Invalidate Lead email addresses
 * - Invalidate Case SuppliedEmail addresses
 * - Prevent accidental emails to real customers from sandbox
 * 
 * Implements SandboxPostCopy interface for automatic execution.
 * Specify this class during sandbox creation to run automatically.
 * 
 * Manual Usage (if needed):
 * PostSandboxRefreshUtility.executeAll();
 * 
 * Or individual methods:
 * PostSandboxRefreshUtility.invalidateContactEmails();
 * PostSandboxRefreshUtility.invalidateLeadEmails();
 * PostSandboxRefreshUtility.invalidateCaseSuppliedEmails();
 */
global without sharing class PostSandboxRefreshUtility implements SandboxPostCopy {
    
    // Email suffix to append to invalidated emails
    private static final String INVALID_EMAIL_SUFFIX = '.invalid';
    private static final Integer BATCH_SIZE = 200;
    
    /**
     * @description No-arg constructor required for SandboxPostCopy interface
     */
    global PostSandboxRefreshUtility() {
        // Required no-arg constructor for SandboxPostCopy interface
        // No initialization needed as all methods are static
    }
    
    /**
     * @description SandboxPostCopy interface method - automatically executed after sandbox creation
     * @param context Contains org ID, sandbox ID, and sandbox name
     */
    global void runApexClass(SandboxContext context) {
        System.debug('=== POST SANDBOX REFRESH AUTOMATION STARTED ===');
        System.debug('Org ID: ' + context.organizationId());
        System.debug('Sandbox ID: ' + context.sandboxId());
        System.debug('Sandbox Name: ' + context.sandboxName());
        
        try {
            // Execute all email invalidation operations
            executeAll();
            
            System.debug('=== POST SANDBOX REFRESH AUTOMATION COMPLETED SUCCESSFULLY ===');
            
        } catch (Exception e) {
            System.debug('=== POST SANDBOX REFRESH AUTOMATION FAILED ===');
            System.debug('Error: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
            // Note: Exception is logged but not re-thrown to avoid breaking sandbox creation
        }
    }
    
    /**
     * @description Execute all post-sandbox refresh operations
     */
    public static void executeAll() {
        System.debug('Starting Post Sandbox Refresh operations...');
        
        try {
            invalidateContactEmails();
            invalidateLeadEmails();
            invalidateCaseSuppliedEmails();
            
            System.debug('Post Sandbox Refresh operations completed successfully');
            
        } catch (Exception e) {
            System.debug('Error in Post Sandbox Refresh operations: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
            throw e;
        }
    }
    
    /**
     * @description Invalidate all Contact email addresses
     * Appends '.invalid' to existing email addresses to prevent accidental sends
     */
    public static void invalidateContactEmails() {
        System.debug('Starting Contact email invalidation...');
        
        try {
            // Query Contacts with valid email addresses (not already invalidated)
            List<Contact> contactsToUpdate = [
                SELECT Id, Email, Name
                FROM Contact 
                WHERE Email != null 
                AND Email != '' 
                AND (NOT Email LIKE '%.invalid')
                LIMIT 10000
            ];
            
            System.debug('Found ' + contactsToUpdate.size() + ' Contacts with valid emails to invalidate');
            
            if (contactsToUpdate.isEmpty()) {
                System.debug('No Contact emails to invalidate');
                return;
            }
            
            // Update emails in batches
            List<Contact> contactBatch = new List<Contact>();
            Integer processedCount = 0;
            
            for (Contact con : contactsToUpdate) {
                con.Email = con.Email + INVALID_EMAIL_SUFFIX;
                contactBatch.add(con);
                
                // Process in batches
                if (contactBatch.size() >= BATCH_SIZE) {
                    update contactBatch;
                    processedCount += contactBatch.size();
                    System.debug('Updated batch of ' + contactBatch.size() + ' Contacts. Total processed: ' + processedCount);
                    contactBatch.clear();
                }
            }
            
            // Update remaining records
            if (!contactBatch.isEmpty()) {
                update contactBatch;
                processedCount += contactBatch.size();
                System.debug('Updated final batch of ' + contactBatch.size() + ' Contacts');
            }
            
            System.debug('Successfully invalidated ' + processedCount + ' Contact email addresses');
            
        } catch (Exception e) {
            System.debug('Error invalidating Contact emails: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
            throw e;
        }
    }
    
    /**
     * @description Invalidate all Lead email addresses
     * Appends '.invalid' to existing email addresses to prevent accidental sends
     */
    public static void invalidateLeadEmails() {
        System.debug('Starting Lead email invalidation...');
        
        try {
            // Query Leads with valid email addresses (not already invalidated)
            List<Lead> leadsToUpdate = [
                SELECT Id, Email, Name, Company
                FROM Lead 
                WHERE Email != null 
                AND Email != '' 
                AND (NOT Email LIKE '%.invalid')
                LIMIT 10000
            ];
            
            System.debug('Found ' + leadsToUpdate.size() + ' Leads with valid emails to invalidate');
            
            if (leadsToUpdate.isEmpty()) {
                System.debug('No Lead emails to invalidate');
                return;
            }
            
            // Update emails in batches
            List<Lead> leadBatch = new List<Lead>();
            Integer processedCount = 0;
            
            for (Lead ld : leadsToUpdate) {
                ld.Email = ld.Email + INVALID_EMAIL_SUFFIX;
                leadBatch.add(ld);
                
                // Process in batches
                if (leadBatch.size() >= BATCH_SIZE) {
                    update leadBatch;
                    processedCount += leadBatch.size();
                    System.debug('Updated batch of ' + leadBatch.size() + ' Leads. Total processed: ' + processedCount);
                    leadBatch.clear();
                }
            }
            
            // Update remaining records
            if (!leadBatch.isEmpty()) {
                update leadBatch;
                processedCount += leadBatch.size();
                System.debug('Updated final batch of ' + leadBatch.size() + ' Leads');
            }
            
            System.debug('Successfully invalidated ' + processedCount + ' Lead email addresses');
            
        } catch (Exception e) {
            System.debug('Error invalidating Lead emails: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
            throw e;
        }
    }
    
    /**
     * @description Invalidate all Case SuppliedEmail addresses
     * Appends '.invalid' to existing SuppliedEmail addresses to prevent accidental sends
     */
    public static void invalidateCaseSuppliedEmails() {
        System.debug('Starting Case SuppliedEmail invalidation...');
        
        try {
            // Query Cases with valid SuppliedEmail addresses (not already invalidated)
            List<Case> casesToUpdate = [
                SELECT Id, SuppliedEmail, CaseNumber, Subject
                FROM Case 
                WHERE SuppliedEmail != null 
                AND SuppliedEmail != '' 
                AND (NOT SuppliedEmail LIKE '%.invalid')
                LIMIT 10000
            ];
            
            System.debug('Found ' + casesToUpdate.size() + ' Cases with valid SuppliedEmails to invalidate');
            
            if (casesToUpdate.isEmpty()) {
                System.debug('No Case SuppliedEmails to invalidate');
                return;
            }
            
            // Update emails in batches
            List<Case> caseBatch = new List<Case>();
            Integer processedCount = 0;
            
            for (Case cs : casesToUpdate) {
                cs.SuppliedEmail = cs.SuppliedEmail + INVALID_EMAIL_SUFFIX;
                caseBatch.add(cs);
                
                // Process in batches
                if (caseBatch.size() >= BATCH_SIZE) {
                    update caseBatch;
                    processedCount += caseBatch.size();
                    System.debug('Updated batch of ' + caseBatch.size() + ' Cases. Total processed: ' + processedCount);
                    caseBatch.clear();
                }
            }
            
            // Update remaining records
            if (!caseBatch.isEmpty()) {
                update caseBatch;
                processedCount += caseBatch.size();
                System.debug('Updated final batch of ' + caseBatch.size() + ' Cases');
            }
            
            System.debug('Successfully invalidated ' + processedCount + ' Case SuppliedEmail addresses');
            
        } catch (Exception e) {
            System.debug('Error invalidating Case SuppliedEmails: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
            throw e;
        }
    }
    
    /**
     * @description Get summary of records that would be affected
     * Useful for testing/validation before running the actual operations
     */
    public static Map<String, Integer> getSummary() {
        Map<String, Integer> summary = new Map<String, Integer>();
        
        try {
            // Count Contacts with valid emails
            Integer contactCount = [
                SELECT COUNT() 
                FROM Contact 
                WHERE Email != null 
                AND Email != '' 
                AND (NOT Email LIKE '%.invalid')
            ];
            
            // Count Leads with valid emails
            Integer leadCount = [
                SELECT COUNT() 
                FROM Lead 
                WHERE Email != null 
                AND Email != '' 
                AND (NOT Email LIKE '%.invalid')
            ];
            
            // Count Cases with valid SuppliedEmails
            Integer caseCount = [
                SELECT COUNT() 
                FROM Case 
                WHERE SuppliedEmail != null 
                AND SuppliedEmail != '' 
                AND (NOT SuppliedEmail LIKE '%.invalid')
            ];
            
            summary.put('Contacts', contactCount);
            summary.put('Leads', leadCount);
            summary.put('Cases', caseCount);
            summary.put('Total', contactCount + leadCount + caseCount);
            
            System.debug('Summary - Contacts: ' + contactCount + ', Leads: ' + leadCount + ', Cases: ' + caseCount + ', Total: ' + (contactCount + leadCount + caseCount));
            
        } catch (Exception e) {
            System.debug('Error getting summary: ' + e.getMessage());
            summary.put('Error', 0);
        }
        
        return summary;
    }
}