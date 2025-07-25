public with sharing class ServiceResourceSkillFinder {
    
    @InvocableMethod(label='Get Service Resource IDs by Skill IDs' 
                     description='Returns a List of Lists containing Service Resource IDs who have at least the given Skill IDs')
    public static List<List<Id>> getQualifiedServiceResources(List<List<Id>> skillIdListWrapper) {
        
        // Validate input
        if (skillIdListWrapper == null || skillIdListWrapper.isEmpty() || skillIdListWrapper[0].isEmpty()) {
            return new List<List<Id>>(); // Return empty list of lists if no skill IDs are provided
        }

        List<Id> skillIds = skillIdListWrapper[0]; // Extract Skill IDs

        // Map to track Service Resource ID and their unique Skill IDs
        Map<Id, Set<Id>> resourceToSkillIds = new Map<Id, Set<Id>>();

        // Query Service Resource Skills and store Skill IDs
        for (ServiceResourceSkill srs : [
            SELECT ServiceResourceId, SkillId 
            FROM ServiceResourceSkill 
            WHERE SkillId IN :skillIds
        ]) {
            if (!resourceToSkillIds.containsKey(srs.ServiceResourceId)) {
                resourceToSkillIds.put(srs.ServiceResourceId, new Set<Id>());
            }
            resourceToSkillIds.get(srs.ServiceResourceId).add(srs.SkillId);
        }

        // Now filter Service Resources who have at least the required skills
        List<Id> qualifiedResourceIds = new List<Id>();
        for (Id resourceId : resourceToSkillIds.keySet()) {
            Set<Id> resourceSkillIds = resourceToSkillIds.get(resourceId);
            
            // Ensure the resource has ALL required skill IDs (but can have extras)
            if (resourceSkillIds.containsAll(skillIds)) {
                qualifiedResourceIds.add(resourceId);
            }
        }

        // Return List<List<Id>> format
        return new List<List<Id>>{qualifiedResourceIds};
    }
}