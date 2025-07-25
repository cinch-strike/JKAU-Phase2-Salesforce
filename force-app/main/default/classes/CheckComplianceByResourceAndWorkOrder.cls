public with sharing class CheckComplianceByResourceAndWorkOrder {
    
    public class FlowInput {
        @InvocableVariable(label='Service Resource ID' required=true)
        public Id serviceResourceId;
        
        @InvocableVariable(label='Work Order ID' required=true)
        public Id workOrderId;
        
        @InvocableVariable(label='Work Order State' required=true)
        public String workOrderState;
        
        @InvocableVariable(label='States with Employees' required=false)
        public String statesWithEmployees;
    }
    
    public class FlowOutput {
        @InvocableVariable(label='Compliance Message')
        public String complianceMessage;
        
        @InvocableVariable(label='Compliance Status')
        public String complianceStatus;
    }
    
    @InvocableMethod(label='Check Compliance by Resource and Work Order' 
                    description='Returns a compliance message and status for a ServiceResource based on WorkOrder Skill Requirements')
    public static List<FlowOutput> checkCompliance(List<FlowInput> inputs) {
        List<FlowOutput> outputs = new List<FlowOutput>();
        
        for (FlowInput input : inputs) {
            FlowOutput output = new FlowOutput();
            
            // Validate input
            if (input.serviceResourceId == null || input.workOrderId == null || input.workOrderState == null) {
                output.complianceMessage = 'Invalid input: Missing ServiceResourceId, WorkOrderId, or WorkOrderState';
                output.complianceStatus = 'Red';
                outputs.add(output);
                continue;
            }
            
            // Query SkillRequirement records related to the WorkOrder
            List<SkillRequirement> skillRequirements = [
                SELECT SkillId, Skills_Type__c, Skill.MasterLabel, Work_Order_State__c, Is_Worker_Compensation_Certificate__c
                FROM SkillRequirement
                WHERE RelatedRecordId = :input.workOrderId
                AND SkillId != null
            ];
            
            // Collect Skill IDs for querying
            Set<Id> allSkillIds = new Set<Id>();
            for (SkillRequirement sr : skillRequirements) {
                if (sr.SkillId != null) {
                    allSkillIds.add(sr.SkillId);
                }
            }
            
            // Query Skill records for names
            List<Skill> skills = [
                SELECT Id, MasterLabel
                FROM Skill
                WHERE Id IN :allSkillIds
            ];
            
            // Query ServiceResourceSkills for the given ServiceResource
            List<ServiceResourceSkill> resourceSkills = [
                SELECT ServiceResourceId, SkillId, EffectiveStartDate, EffectiveEndDate
                FROM ServiceResourceSkill
                WHERE ServiceResourceId = :input.serviceResourceId
                AND SkillId IN :allSkillIds
                AND EffectiveStartDate <= :System.now()
            ];
            
            // Query WorkOrder to get AccountId and Account.Site_Induction__c
            WorkOrder wo = [SELECT Id, AccountId, Account.Site_Induction__c FROM WorkOrder WHERE Id = :input.workOrderId LIMIT 1];
            
            // Use ComplianceUtility to compute compliance
            ComplianceUtility.ComplianceResult result = ComplianceUtility.checkCompliance(
                input.serviceResourceId,
                input.workOrderState,
                input.statesWithEmployees,
                skillRequirements,
                resourceSkills,
                skills,
                wo.AccountId,
                wo.Account.Site_Induction__c
            );
            
            output.complianceMessage = result.complianceMessage;
            output.complianceStatus = result.complianceStatus;
            outputs.add(output);
        }
        
        return outputs;
    }
}