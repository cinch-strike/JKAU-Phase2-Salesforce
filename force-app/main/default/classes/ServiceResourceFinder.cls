public without sharing class ServiceResourceFinder {
    
    public class FlowInput {
        @InvocableVariable(label='Territory ID' required=true)
        public Id territoryId;
        
        @InvocableVariable(label='Work Order State' required=true)
        public String workOrderState;
        
        @InvocableVariable(label='Skill Requirements' required=true)
        public List<SkillRequirement> skillRequirements;
        
        @InvocableVariable(label='Work Order ID' required=true)
        public Id workOrderId;
    }
    
    public class FlowOutput {
        @InvocableVariable(label='Service Resources')
        public List<ServiceResource> serviceResources;
    }
    
    // Comparator class to sort ServiceResource by Internal_Rating__c DESC, nulls last
    private class ServiceResourceComparator implements Comparable {
        private ServiceResource sr;
        
        public ServiceResourceComparator(ServiceResource sr) {
            this.sr = sr;
        }
        
        public Integer compareTo(Object compareTo) {
            ServiceResourceComparator other = (ServiceResourceComparator) compareTo;
            Decimal rating1 = sr.Internal_Rating__c != null ? sr.Internal_Rating__c : -1;
            Decimal rating2 = other.sr.Internal_Rating__c != null ? other.sr.Internal_Rating__c : -1;
            
            if (rating1 == rating2) return 0;
            return rating1 > rating2 ? -1 : 1; // DESC order, nulls (-1) last
        }
    }
    
    @InvocableMethod(label='Find Service Resources by Territory and Skills' 
                    description='Returns a list of ServiceResource records with compliance messages and status based on Territory ID, WorkOrder State, WorkOrder ID, and Skill Requirements')
    public static List<FlowOutput> findServiceResources(List<FlowInput> inputs) {
        List<FlowOutput> outputs = new List<FlowOutput>();
        
        for (FlowInput input : inputs) {
            FlowOutput output = new FlowOutput();
            output.serviceResources = new List<ServiceResource>();
            
            // Validate input
            if (input.territoryId == null || input.workOrderState == null || input.skillRequirements == null || input.skillRequirements.isEmpty() || input.workOrderId == null) {
                outputs.add(output);
                continue;
            }
            
            // Query WorkOrder to get AccountId and Account.Site_Induction__c
            WorkOrder wo = [SELECT Id, AccountId, Account.Site_Induction__c FROM WorkOrder WHERE Id = :input.workOrderId LIMIT 1];
            
            // Collect Skill IDs for querying
            Set<Id> allSkillIds = new Set<Id>();
            Set<Id> requiredSkillIds = new Set<Id>();
            Set<Id> preferredSkillIds = new Set<Id>();
            
            for (SkillRequirement sr : input.skillRequirements) {
                if (sr.SkillId != null && sr.Skills_Type__c != null) {
                    allSkillIds.add(sr.SkillId);
                    if (sr.Skills_Type__c == 'Required') {
                        requiredSkillIds.add(sr.SkillId);
                    } else if (sr.Skills_Type__c == 'Preferred') {
                        preferredSkillIds.add(sr.SkillId);
                    }
                }
            }
            
            // COMMENTED OUT: Early exit for preferred-only skills testing
            // if (requiredSkillIds.isEmpty()) {
            //     outputs.add(output);
            //     continue;
            // }
            
            // Query Skill records for names
            List<Skill> skills = [
                SELECT Id, MasterLabel
                FROM Skill
                WHERE Id IN :allSkillIds
            ];
            
            // Query active ServiceTerritoryMembers for the given Territory, including Yes/No fields
            List<ServiceTerritoryMember> territoryMembers = [
                SELECT ServiceResourceId, 
                       ServiceResource.Name, 
                       ServiceResource.Account.Name,
                       ServiceResource.Account.Workers_in_Australia_Capital_Territory__c,
                       ServiceResource.Account.Workers_in_New_South_Wales__c,
                       ServiceResource.Account.Workers_in_Northern_Territory__c,
                       ServiceResource.Account.Workers_in_Queensland__c,
                       ServiceResource.Account.Workers_in_South_Australia__c,
                       ServiceResource.Account.Workers_in_Tasmania__c,
                       ServiceResource.Account.Workers_in_Victoria__c,
                       ServiceResource.Account.Workers_in_Western_Australia__c,
                       ServiceResource.Internal_Rating__c,
                       ServiceResource.Compliance__c
                FROM ServiceTerritoryMember
                WHERE ServiceTerritoryId = :input.territoryId
                AND ServiceResource.IsActive = TRUE
                AND ServiceResource.Account.Status__c != 'Inactive'
                AND EffectiveStartDate <= :System.now()
                AND (EffectiveEndDate = null OR EffectiveEndDate > :System.now())
            ];
            
            // Get ServiceResourceIds from territory members
            Set<Id> resourceIds = new Set<Id>();
            for (ServiceTerritoryMember stm : territoryMembers) {
                resourceIds.add(stm.ServiceResourceId);
            }
            
            if (resourceIds.isEmpty()) {
                outputs.add(output);
                continue;
            }
            
            // Query all ServiceResourceSkills for relevant resources and skills
            List<ServiceResourceSkill> allResourceSkills = [
                SELECT ServiceResourceId, SkillId, EffectiveStartDate, EffectiveEndDate
                FROM ServiceResourceSkill
                WHERE ServiceResourceId IN :resourceIds
                AND SkillId IN :allSkillIds
                AND EffectiveStartDate <= :System.now()
            ];
            
            // Build output list of ServiceResource records
            List<ServiceResource> topTier = new List<ServiceResource>();
            List<ServiceResource> secondTier = new List<ServiceResource>();
            List<ServiceResource> expiredTier = new List<ServiceResource>();
            
            for (ServiceTerritoryMember stm : territoryMembers) {
                Id resourceId = stm.ServiceResourceId;
                
                // Assemble statesWithEmployees from Yes/No fields
                List<String> states = new List<String>();
                if (stm.ServiceResource.Account != null) {
                    if (stm.ServiceResource.Account.Workers_in_Australia_Capital_Territory__c == 'Yes') states.add('ACT');
                    if (stm.ServiceResource.Account.Workers_in_New_South_Wales__c == 'Yes') states.add('NSW');
                    if (stm.ServiceResource.Account.Workers_in_Northern_Territory__c == 'Yes') states.add('NT');
                    if (stm.ServiceResource.Account.Workers_in_Queensland__c == 'Yes') states.add('QLD');
                    if (stm.ServiceResource.Account.Workers_in_South_Australia__c == 'Yes') states.add('SA');
                    if (stm.ServiceResource.Account.Workers_in_Tasmania__c == 'Yes') states.add('TAS');
                    if (stm.ServiceResource.Account.Workers_in_Victoria__c == 'Yes') states.add('VIC');
                    if (stm.ServiceResource.Account.Workers_in_Western_Australia__c == 'Yes') states.add('WA');
                }
                String statesWithEmployees = states.isEmpty() ? null : String.join(states, ';');
                System.debug('Assembled statesWithEmployees: ' + statesWithEmployees);
                
                // Use ComplianceUtility to compute compliance
                ComplianceUtility.ComplianceResult complianceResult = ComplianceUtility.checkCompliance(
                    resourceId,
                    input.workOrderState,
                    statesWithEmployees,
                    input.skillRequirements,
                    allResourceSkills,
                    skills,
                    wo.AccountId,
                    wo.Account.Site_Induction__c
                );
                String complianceMessage = complianceResult.complianceMessage;
                String complianceStatus = complianceResult.complianceStatus;
                
                if (complianceMessage.startsWith('Missing required skill')) {
                    System.debug('Skipping resource ' + resourceId + ' due to: ' + complianceMessage);
                    continue;
                }
                
                // For preferred-only scenarios, skip resources that don't have any preferred skills
                if (requiredSkillIds.isEmpty() && (complianceMessage.contains('none of the preferred skills') || !complianceMessage.contains('at least 1 of the preferred skills'))) {
                    System.debug('Skipping resource ' + resourceId + ' - no preferred skills match in preferred-only scenario: ' + complianceMessage);
                    continue;
                }
                
                ServiceResource sr = new ServiceResource(
                    Id = stm.ServiceResourceId,
                    Name = stm.ServiceResource.Name,
                    Account_Name_Display__c = stm.ServiceResource.Account != null ? stm.ServiceResource.Account.Name : null,
                    Internal_Rating__c = stm.ServiceResource.Internal_Rating__c,
                    Compliance__c = complianceMessage,
                    Compliance_Status__c = complianceStatus,
                    States_with_Employees__c = statesWithEmployees
                );
                
                if (complianceMessage.startsWith('Required skill expired')) {
                    expiredTier.add(sr);
                } else if (complianceMessage == 'Meets all required and preferred requirements') {
                    topTier.add(sr);
                } else if (complianceMessage.startsWith('Missing certificate') || complianceMessage.startsWith('Missing preferred skill')) {
                    secondTier.add(sr);
                } else if (complianceMessage.contains('preferred skills')) {
                    // Handle preferred-only compliance messages
                    topTier.add(sr);
                }
            }
            
            // Sort each tier by Internal_Rating__c DESC, nulls last
            List<ServiceResourceComparator> topTierComparators = new List<ServiceResourceComparator>();
            for (ServiceResource sr : topTier) {
                topTierComparators.add(new ServiceResourceComparator(sr));
            }
            topTierComparators.sort();
            topTier.clear();
            for (ServiceResourceComparator comparator : topTierComparators) {
                topTier.add(comparator.sr);
            }
            
            List<ServiceResourceComparator> secondTierComparators = new List<ServiceResourceComparator>();
            for (ServiceResource sr : secondTier) {
                secondTierComparators.add(new ServiceResourceComparator(sr));
            }
            secondTierComparators.sort();
            secondTier.clear();
            for (ServiceResourceComparator comparator : secondTierComparators) {
                secondTier.add(comparator.sr);
            }
            
            List<ServiceResourceComparator> expiredTierComparators = new List<ServiceResourceComparator>();
            for (ServiceResource sr : expiredTier) {
                expiredTierComparators.add(new ServiceResourceComparator(sr));
            }
            expiredTierComparators.sort();
            expiredTier.clear();
            for (ServiceResourceComparator comparator : expiredTierComparators) {
                expiredTier.add(comparator.sr);
            }
            
            output.serviceResources.addAll(topTier);
            output.serviceResources.addAll(secondTier);
            output.serviceResources.addAll(expiredTier);
            
            outputs.add(output);
        }
        
        return outputs;
    }
}