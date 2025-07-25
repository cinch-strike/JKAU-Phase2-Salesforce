@IsTest
private class WorkOrderLineItemControllerTest {

    @TestSetup
    static void setupTestData() {
        // Create a Pricebook
        Id standardPBId = Test.getStandardPricebookId();
        
        Pricebook2 customPB = new Pricebook2(
            Name = 'JKFM Pricebook',
            IsActive = true
        );
        insert customPB;

        // Create Products
        Product2 product1 = new Product2(Name = 'FM - Plumbing', IsActive = true);
        Product2 product2 = new Product2(Name = 'FM - Electrical', IsActive = true);
        insert new List<Product2>{ product1, product2 };

        // Create Pricebook Entries
        PricebookEntry pbeStandard1 = new PricebookEntry(
            Pricebook2Id = standardPBId,
            Product2Id = product1.Id,
            UnitPrice = 100.00,
            IsActive = true
        );
        PricebookEntry pbeStandard2 = new PricebookEntry(
            Pricebook2Id = standardPBId,
            Product2Id = product2.Id,
            UnitPrice = 100.00,
            IsActive = true
        );
        PricebookEntry pbe1 = new PricebookEntry(
            Pricebook2Id = customPB.Id,
            Product2Id = product1.Id,
            UnitPrice = 100.00,
            IsActive = true,
            UseStandardPrice = false
        );
        PricebookEntry pbe2 = new PricebookEntry(
            Pricebook2Id = customPB.Id,
            Product2Id = product2.Id,
            UnitPrice = 150.00,
            IsActive = true,
            UseStandardPrice = false
        );
        insert new List<PricebookEntry>{pbeStandard1, pbeStandard2, pbe1, pbe2 };
    }

    @IsTest
    static void testGetPricebooks() {
        Test.startTest();
        List<Pricebook2> pricebooks = WorkOrderLineItemController.getPricebooks();
        Test.stopTest();

        System.assertNotEquals(0, pricebooks.size(), 'Should return at least one active pricebook');
    }

    @IsTest
    static void testGetProducts() {
        // Fetch custom pricebook ID
        Pricebook2 pb = [SELECT Id FROM Pricebook2 WHERE Name = 'JKFM Pricebook' LIMIT 1];

        Test.startTest();
        List<Product2> products = WorkOrderLineItemController.getProducts(pb.Id, 'FM');
        Test.stopTest();

        System.assertEquals(2, products.size(), 'Should return matching products from pricebook');
    }

    @IsTest
    static void testGetUnitPrice() {
        Pricebook2 pb = [SELECT Id FROM Pricebook2 WHERE Name = 'JKFM Pricebook' LIMIT 1];
        Product2 prod = [SELECT Id FROM Product2 WHERE Name = 'FM - Plumbing' LIMIT 1];

        Test.startTest();
        Decimal price = WorkOrderLineItemController.getUnitPrice(prod.Id, pb.Id);
        Test.stopTest();

        System.assertEquals(100.00, price, 'Unit price should match the PricebookEntry value');
    }

    @IsTest
    static void testGetUnitPriceWhenNotFound() {
        // Create a product not in pricebook
        Product2 prod = new Product2(Name = 'Unpriced Product', IsActive = true);
        insert prod;

        Pricebook2 pb = [SELECT Id FROM Pricebook2 WHERE Name = 'JKFM Pricebook' LIMIT 1];

        Test.startTest();
        Decimal price = WorkOrderLineItemController.getUnitPrice(prod.Id, pb.Id);
        Test.stopTest();

        System.assertEquals(0, price, 'Should return 0 if no PricebookEntry found');
    }
}