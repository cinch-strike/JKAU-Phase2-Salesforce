public class ServiceResourceWrapper {
    @AuraEnabled
    public Id serviceResourceId { get; set; }
    @AuraEnabled
    public String serviceResourceName { get; set; }
    @AuraEnabled
    public String complianceMessages { get; set; }
    
    public ServiceResourceWrapper() {
        this.serviceResourceId = null;
        this.serviceResourceName = '';
        this.complianceMessages = '';
    }
    
    public ServiceResourceWrapper(Id resourceId, String resourceName, String messages) {
        this.serviceResourceId = resourceId;
        this.serviceResourceName = resourceName;
        this.complianceMessages = messages;
    }
}