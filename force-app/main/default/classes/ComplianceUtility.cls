public with sharing class ComplianceUtility {
    
    public class ComplianceResult {
        public String complianceMessage;
        public String complianceStatus;
        
        public ComplianceResult(String message, String status) {
            this.complianceMessage = message;
            this.complianceStatus = status;
        }
    }
    
    public static ComplianceResult checkCompliance(
        Id serviceResourceId,
        String workOrderState,
        String statesWithEmployees,
        List<SkillRequirement> skillRequirements,
        List<ServiceResourceSkill> resourceSkills,
        List<Skill> skills,
        Id workOrderAccountId,
        Boolean siteInductionRequired
    ) {
        // Initialize result
        ComplianceResult result = new ComplianceResult('', 'Red');
        
        // Validate inputs
        if (serviceResourceId == null || skillRequirements == null || skillRequirements.isEmpty()) {
            result.complianceMessage = 'Invalid input: ServiceResourceId or SkillRequirements missing';
            return result;
        }
        
        // Separate Required and Preferred Skill IDs and collect Skill IDs
        Set<Id> requiredSkillIds = new Set<Id>();
        Set<Id> preferredSkillIds = new Set<Id>();
        Set<Id> allSkillIds = new Set<Id>();
        Map<Id, String> skillIdToName = new Map<Id, String>();
        Map<Id, String> skillIdToStateCode = new Map<Id, String>();
        Map<Id, Boolean> skillIdToCertificate = new Map<Id, Boolean>();
        
        // Collect skill IDs and metadata
        for (SkillRequirement sr : skillRequirements) {
            if (sr.SkillId != null && sr.Skills_Type__c != null) {
                if (sr.Skills_Type__c == 'Required') {
                    requiredSkillIds.add(sr.SkillId);
                } else if (sr.Skills_Type__c == 'Preferred') {
                    preferredSkillIds.add(sr.SkillId);
                }
                allSkillIds.add(sr.SkillId);
                skillIdToStateCode.put(sr.SkillId, sr.Work_Order_State__c);
                skillIdToCertificate.put(sr.SkillId, sr.Is_Worker_Compensation_Certificate__c == true);
                System.debug('SkillRequirement - SkillId: ' + sr.SkillId + ', Type: ' + sr.Skills_Type__c + ', State: ' + sr.Work_Order_State__c + ', IsCertificate: ' + sr.Is_Worker_Compensation_Certificate__c);
            }
        }
        
        if (requiredSkillIds.isEmpty()) {
            // Check if we have preferred skills to evaluate
            if (preferredSkillIds.isEmpty()) {
                result.complianceMessage = 'No required or preferred skills specified';
                return result;
            }
            // Handle preferred-only scenario
            return checkPreferredOnlyCompliance(serviceResourceId, preferredSkillIds, resourceSkills, skillIdToName, result);
        }
        
        // Collect skill IDs from resourceSkills to cover expired skills
        for (ServiceResourceSkill srs : resourceSkills) {
            if (srs.SkillId != null) {
                allSkillIds.add(srs.SkillId);
            }
        }
        
        // Populate skill names from provided Skill records
        for (Skill skill : skills) {
            if (skill.Id != null) {
                skillIdToName.put(skill.Id, skill.MasterLabel != null ? skill.MasterLabel : 'Unknown Skill (ID: ' + skill.Id + ')');
                System.debug('Skill Name Mapping - Id: ' + skill.Id + ', MasterLabel: ' + skill.MasterLabel);
            }
        }
        
        // Fallback for missing skill names
        for (Id skillId : allSkillIds) {
            if (!skillIdToName.containsKey(skillId)) {
                skillIdToName.put(skillId, 'Unknown Skill (ID: ' + skillId + ')');
                System.debug('Missing Skill Name - Id: ' + skillId + ', Using fallback');
            }
        }
        
        // Determine if certificate skill is required
        Boolean requiresCertificate = workOrderState != null && String.isNotBlank(statesWithEmployees) && statesWithEmployees.contains(workOrderState);
        System.debug('Certificate Check - requiresCertificate: ' + requiresCertificate + ', workOrderState: ' + workOrderState + ', statesWithEmployees: ' + statesWithEmployees);
        
        // Identify certificate skill
        Id certificateSkillId = null;
        if (requiresCertificate) {
            for (SkillRequirement sr : skillRequirements) {
                if (sr.SkillId != null && skillIdToCertificate.get(sr.SkillId) == true && skillIdToStateCode.get(sr.SkillId) == workOrderState) {
                    certificateSkillId = sr.SkillId;
                    System.debug('Certificate Skill Identified - SkillId: ' + certificateSkillId + ', MasterLabel: ' + skillIdToName.get(certificateSkillId));
                    break;
                }
            }
        }
        
        // Check Site Induction compliance if required
        Id siteInductionSkillId = null;
        for (Skill skill : skills) {
            if (skill.MasterLabel == 'Site Induction') {
                siteInductionSkillId = skill.Id;
                break;
            }
        }
        Boolean hasSiteInduction = false;
        if (siteInductionRequired && siteInductionSkillId != null && workOrderAccountId != null) {
            hasSiteInduction = ![
                SELECT Id
                FROM Site_Induction__c
                WHERE Client__c = :workOrderAccountId
                AND Service_Resource__c = :serviceResourceId
                LIMIT 1
            ].isEmpty();
            System.debug('Site Induction Check - hasSiteInduction: ' + hasSiteInduction + ', serviceResourceId: ' + serviceResourceId + ', workOrderAccountId: ' + workOrderAccountId);
        }
        
        // Map to track skills
        Set<Id> requiredSkills = new Set<Id>();
        Set<Id> preferredSkills = new Set<Id>();
        Set<Id> expiredRequiredSkills = new Set<Id>();
        
        // Process ServiceResourceSkills
        for (ServiceResourceSkill srs : resourceSkills) {
            if (srs.ServiceResourceId != serviceResourceId || srs.SkillId == null) {
                continue;
            }
            Boolean isExpired = srs.EffectiveEndDate != null && srs.EffectiveEndDate <= System.now();
            System.debug('Processing ServiceResourceSkill - SkillId: ' + srs.SkillId + ', MasterLabel: ' + skillIdToName.get(srs.SkillId) + ', Expired: ' + isExpired);
            
            if (requiredSkillIds.contains(srs.SkillId)) {
                if (!isExpired) {
                    requiredSkills.add(srs.SkillId);
                } else {
                    expiredRequiredSkills.add(srs.SkillId);
                }
            } else if (preferredSkillIds.contains(srs.SkillId) && !isExpired) {
                if (srs.SkillId == siteInductionSkillId) {
                    if (hasSiteInduction) {
                        preferredSkills.add(srs.SkillId);
                        System.debug('Added Site Induction to preferredSkills: ' + srs.SkillId);
                    }
                } else {
                    preferredSkills.add(srs.SkillId);
                    System.debug('Added preferred skill to preferredSkills: ' + srs.SkillId + ', MasterLabel: ' + skillIdToName.get(srs.SkillId));
                }
            }
        }
        System.debug('Final preferredSkills: ' + preferredSkills);
        
        // Exclude certificate skill from preferred skills check only if required
        Set<Id> effectivePreferredSkillIds = new Set<Id>(preferredSkillIds);
        if (certificateSkillId != null && requiresCertificate) {
            effectivePreferredSkillIds.remove(certificateSkillId);
            System.debug('Certificate Skill Excluded from Preferred - effectivePreferredSkillIds: ' + effectivePreferredSkillIds);
        }
        if (!requiresCertificate) {
            Set<Id> toRemove = new Set<Id>();
            for (Id skillId : preferredSkillIds) {
                if (skillIdToCertificate.get(skillId) == true) {
                    toRemove.add(skillId);
                }
            }
            effectivePreferredSkillIds.removeAll(toRemove);
            System.debug('All Certificate Skills Excluded - effectivePreferredSkillIds: ' + effectivePreferredSkillIds);
        }
        
        // Check for expired required skills
        if (!expiredRequiredSkills.isEmpty()) {
            List<String> expiredSkillNames = new List<String>();
            for (Id skillId : expiredRequiredSkills) {
                expiredSkillNames.add(skillIdToName.get(skillId));
            }
            result.complianceMessage = 'Required skill expired: ' + String.join(expiredSkillNames, ', ');
            System.debug('Expired Skills: ' + result.complianceMessage);
            return result;
        }
        
        // Check if all required skills are present
        Boolean hasAllRequired = requiredSkills.containsAll(requiredSkillIds);
        if (!hasAllRequired) {
            List<String> missingRequiredSkills = new List<String>();
            for (Id skillId : requiredSkillIds) {
                if (!requiredSkills.contains(skillId)) {
                    missingRequiredSkills.add(skillIdToName.get(skillId));
                }
            }
            result.complianceMessage = 'Missing required skill: ' + String.join(missingRequiredSkills, ', ');
            System.debug('Missing Required Skills: ' + result.complianceMessage);
            return result;
        }
        
        // Check certificate skill and preferred skills
        List<String> missingSkills = new List<String>();
        if (requiresCertificate && certificateSkillId != null && !preferredSkills.contains(certificateSkillId)) {
            String stateName = workOrderState != null ? workOrderState : 'Unknown State';
            missingSkills.add('Worker Compensation Certificate for ' + stateName);
            System.debug('Added certificate to missingSkills: Worker Compensation Certificate for ' + stateName);
        }
        
        if (siteInductionRequired && siteInductionSkillId != null && effectivePreferredSkillIds.contains(siteInductionSkillId) && !preferredSkills.contains(siteInductionSkillId)) {
            missingSkills.add('Site Induction');
            System.debug('Added Site Induction to missingSkills');
        }
        
        for (Id prefSkillId : effectivePreferredSkillIds) {
            if (prefSkillId != siteInductionSkillId && !preferredSkills.contains(prefSkillId)) {
                missingSkills.add(skillIdToName.get(prefSkillId));
                System.debug('Added preferred skill to missingSkills: ' + skillIdToName.get(prefSkillId));
            }
        }
        
        if (missingSkills.isEmpty()) {
            result.complianceMessage = 'Meets all required and preferred requirements';
            result.complianceStatus = 'Green';
            System.debug('All Skills Met: ' + result.complianceMessage);
        } else {
            result.complianceMessage = 'Missing ' + (requiresCertificate && missingSkills.contains('Worker Compensation Certificate for ' + workOrderState) ? 'certificate and/or preferred skill: ' : 'preferred skill: ') + String.join(missingSkills, ', ');
            result.complianceStatus = 'Red';
            System.debug('Missing Skills: ' + result.complianceMessage);
        }
        
        return result;
    }
    
    /**
     * @description Handle compliance checking for preferred-only skills scenarios
     * @param serviceResourceId The ID of the service resource to check
     * @param preferredSkillIds Set of preferred skill IDs to check
     * @param resourceSkills List of ServiceResourceSkill records for the resource
     * @param skillIdToName Map of skill IDs to skill names for messaging
     * @param result The ComplianceResult object to populate
     * @return ComplianceResult with appropriate message and status
     */
    private static ComplianceResult checkPreferredOnlyCompliance(
        Id serviceResourceId, 
        Set<Id> preferredSkillIds, 
        List<ServiceResourceSkill> resourceSkills,
        Map<Id, String> skillIdToName,
        ComplianceResult result
    ) {
        // Count active preferred skills that the resource has
        Integer activePreferredCount = 0;
        Set<Id> resourceActivePreferredSkills = new Set<Id>();
        
        for (ServiceResourceSkill srs : resourceSkills) {
            if (srs.ServiceResourceId == serviceResourceId && 
                preferredSkillIds.contains(srs.SkillId) &&
                (srs.EffectiveEndDate == null || srs.EffectiveEndDate > System.now())) {
                activePreferredCount++;
                resourceActivePreferredSkills.add(srs.SkillId);
            }
        }
        
        System.debug('Preferred-only mode - Resource: ' + serviceResourceId + 
                    ', Active preferred skills: ' + activePreferredCount + 
                    ' of ' + preferredSkillIds.size());
        
        if (activePreferredCount > 0) {
            result.complianceMessage = 'Resource has at least 1 of the preferred skills';
            result.complianceStatus = 'Green';
            System.debug('Preferred Skills Met: ' + result.complianceMessage);
        } else {
            result.complianceMessage = 'Resource has none of the preferred skills';
            result.complianceStatus = 'Red';
            System.debug('No Preferred Skills: ' + result.complianceMessage);
        }
        
        return result;
    }
}