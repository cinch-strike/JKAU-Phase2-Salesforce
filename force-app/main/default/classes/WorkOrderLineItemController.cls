public with sharing class WorkOrderLineItemController {
    
    @AuraEnabled(cacheable=true)
    public static List<Pricebook2> getPricebooks() {
        return [SELECT Id, Name FROM Pricebook2 WHERE IsActive = TRUE];
    }

    @AuraEnabled(cacheable=true)
    public static List<Product2> getProducts(String pricebookId, String searchTerm) {
        return [
            SELECT Id, Name 
            FROM Product2 
            WHERE Id IN (
                SELECT Product2Id 
                FROM PricebookEntry 
                WHERE Pricebook2Id = :pricebookId 
                AND IsActive = TRUE
            )
            AND Name LIKE :('%' + searchTerm + '%')
            LIMIT 10
        ];
    }

    @AuraEnabled(cacheable=true)
    public static Decimal getUnitPrice(Id productId, Id pricebookId) {
        List<PricebookEntry> entries = [
            SELECT UnitPrice 
            FROM PricebookEntry 
            WHERE Product2Id = :productId 
            AND Pricebook2Id = :pricebookId 
            AND IsActive = TRUE
            LIMIT 1
        ];
        return (entries.isEmpty()) ? 0 : entries[0].UnitPrice;
    }
}