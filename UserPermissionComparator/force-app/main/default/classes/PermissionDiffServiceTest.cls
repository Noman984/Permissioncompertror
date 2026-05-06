/**
 * @description Test class for PermissionDiffService
 * @author Salesforce Architect
 * @date 2025
 */
@isTest
private class PermissionDiffServiceTest {
    
    /**
     * Test comparePermissions with different object permissions
     */
    @isTest
    static void testCompareObjectPermissions() {
        // Create User A permissions
        PermissionWrappers.EffectivePermissions permsA = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.ObjectPermissionMeta objPermA = new PermissionWrappers.ObjectPermissionMeta('Account');
        objPermA.allowRead = true;
        objPermA.allowCreate = true;
        objPermA.allowEdit = true;
        permsA.objectPermissions.put('Account', objPermA);
        
        // Create User B permissions
        PermissionWrappers.EffectivePermissions permsB = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.ObjectPermissionMeta objPermB = new PermissionWrappers.ObjectPermissionMeta('Account');
        objPermB.allowRead = true;
        objPermB.allowCreate = false;
        objPermB.allowEdit = false;
        permsB.objectPermissions.put('Account', objPermB);
        
        // Add unique permission to User B
        PermissionWrappers.ObjectPermissionMeta contactPerm = new PermissionWrappers.ObjectPermissionMeta('Contact');
        contactPerm.allowRead = true;
        permsB.objectPermissions.put('Contact', contactPerm);
        
        Test.startTest();
        PermissionWrappers.PermissionComparison comparison = PermissionDiffService.comparePermissions(
            permsA, permsB, 'User A', 'User B'
        );
        Test.stopTest();
        
        // Verify comparison
        System.assertNotEquals(null, comparison, 'Comparison should not be null');
        System.assertEquals('User A', comparison.userAName, 'User A name should match');
        System.assertEquals('User B', comparison.userBName, 'User B name should match');
        
        // Account should be in "Different" because permissions differ
        System.assert(
            comparison.objectPermissions.different.size() > 0 || 
            comparison.objectPermissions.userAOnly.size() > 0,
            'Should have differences in object permissions'
        );
        
        // Contact should be in "User B Only"
        Boolean foundContact = false;
        for (PermissionWrappers.ComparisonItem item : comparison.objectPermissions.userBOnly) {
            if (item.name == 'Contact') {
                foundContact = true;
                break;
            }
        }
        System.assert(foundContact, 'Contact should be in User B only');
    }
    
    /**
     * Test comparePermissions with identical permissions
     */
    @isTest
    static void testCompareIdenticalPermissions() {
        // Create identical permissions for both users
        PermissionWrappers.EffectivePermissions permsA = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.ObjectPermissionMeta objPermA = new PermissionWrappers.ObjectPermissionMeta('Account');
        objPermA.allowRead = true;
        objPermA.allowCreate = true;
        permsA.objectPermissions.put('Account', objPermA);
        
        PermissionWrappers.EffectivePermissions permsB = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.ObjectPermissionMeta objPermB = new PermissionWrappers.ObjectPermissionMeta('Account');
        objPermB.allowRead = true;
        objPermB.allowCreate = true;
        permsB.objectPermissions.put('Account', objPermB);
        
        Test.startTest();
        PermissionWrappers.PermissionComparison comparison = PermissionDiffService.comparePermissions(
            permsA, permsB, 'User A', 'User B'
        );
        Test.stopTest();
        
        // Verify all permissions are common
        System.assert(comparison.objectPermissions.common.size() > 0, 'Should have common permissions');
        System.assertEquals(0, comparison.objectPermissions.userAOnly.size(), 'Should have no User A only permissions');
        System.assertEquals(0, comparison.objectPermissions.userBOnly.size(), 'Should have no User B only permissions');
    }
    
    /**
     * Test field permission comparison
     */
    @isTest
    static void testCompareFieldPermissions() {
        // Create User A permissions
        PermissionWrappers.EffectivePermissions permsA = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.FieldPermissionMeta fieldPermA = new PermissionWrappers.FieldPermissionMeta('Account', 'Industry');
        fieldPermA.allowRead = true;
        fieldPermA.allowEdit = true;
        permsA.fieldPermissions.put('Account.Industry', fieldPermA);
        
        // Create User B permissions (read-only)
        PermissionWrappers.EffectivePermissions permsB = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.FieldPermissionMeta fieldPermB = new PermissionWrappers.FieldPermissionMeta('Account', 'Industry');
        fieldPermB.allowRead = true;
        fieldPermB.allowEdit = false;
        permsB.fieldPermissions.put('Account.Industry', fieldPermB);
        
        Test.startTest();
        PermissionWrappers.PermissionComparison comparison = PermissionDiffService.comparePermissions(
            permsA, permsB, 'User A', 'User B'
        );
        Test.stopTest();
        
        // Verify field permissions differ
        System.assert(
            comparison.fieldPermissions.different.size() > 0,
            'Should have different field permissions'
        );
    }
    
    /**
     * Test system permission comparison
     */
    @isTest
    static void testCompareSystemPermissions() {
        // Create User A permissions
        PermissionWrappers.EffectivePermissions permsA = new PermissionWrappers.EffectivePermissions();
        permsA.systemPermissions.put('ModifyAllData', true);
        permsA.systemPermissions.put('ViewAllData', true);
        
        // Create User B permissions
        PermissionWrappers.EffectivePermissions permsB = new PermissionWrappers.EffectivePermissions();
        permsB.systemPermissions.put('ViewAllData', true);
        
        Test.startTest();
        PermissionWrappers.PermissionComparison comparison = PermissionDiffService.comparePermissions(
            permsA, permsB, 'User A', 'User B'
        );
        Test.stopTest();
        
        // Verify ModifyAllData is User A only
        Boolean foundModifyAll = false;
        for (PermissionWrappers.ComparisonItem item : comparison.systemPermissions.userAOnly) {
            if (item.name == 'ModifyAllData') {
                foundModifyAll = true;
                break;
            }
        }
        System.assert(foundModifyAll, 'ModifyAllData should be in User A only');
        
        // Verify ViewAllData is common
        Boolean foundViewAll = false;
        for (PermissionWrappers.ComparisonItem item : comparison.systemPermissions.common) {
            if (item.name == 'ViewAllData') {
                foundViewAll = true;
                break;
            }
        }
        System.assert(foundViewAll, 'ViewAllData should be common');
    }
    
    /**
     * Test user permission comparison
     */
    @isTest
    static void testCompareUserPermissions() {
        // Create User A permissions
        PermissionWrappers.EffectivePermissions permsA = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.UserPermissionMeta userPermA = new PermissionWrappers.UserPermissionMeta('ApiEnabled', true);
        permsA.userPermissions.put('ApiEnabled', userPermA);
        
        // Create User B permissions (no API access)
        PermissionWrappers.EffectivePermissions permsB = new PermissionWrappers.EffectivePermissions();
        
        Test.startTest();
        PermissionWrappers.PermissionComparison comparison = PermissionDiffService.comparePermissions(
            permsA, permsB, 'User A', 'User B'
        );
        Test.stopTest();
        
        // Verify ApiEnabled is User A only
        System.assert(
            comparison.userPermissions.userAOnly.size() > 0,
            'Should have User A only permissions'
        );
    }
    
    /**
     * Test Apex access comparison
     */
    @isTest
    static void testCompareApexAccess() {
        // Create User A permissions
        PermissionWrappers.EffectivePermissions permsA = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.ApexAccessMeta apexA = new PermissionWrappers.ApexAccessMeta('TestClass', true);
        permsA.apexAccess.put('TestClass', apexA);
        
        // Create User B permissions
        PermissionWrappers.EffectivePermissions permsB = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.ApexAccessMeta apexB = new PermissionWrappers.ApexAccessMeta('AnotherClass', true);
        permsB.apexAccess.put('AnotherClass', apexB);
        
        Test.startTest();
        PermissionWrappers.PermissionComparison comparison = PermissionDiffService.comparePermissions(
            permsA, permsB, 'User A', 'User B'
        );
        Test.stopTest();
        
        // Verify both have unique Apex classes
        System.assert(
            comparison.apexAccess.userAOnly.size() > 0,
            'Should have User A only Apex access'
        );
        System.assert(
            comparison.apexAccess.userBOnly.size() > 0,
            'Should have User B only Apex access'
        );
    }
    
    /**
     * Test tab visibility comparison
     */
    @isTest
    static void testCompareTabVisibility() {
        // Create User A permissions
        PermissionWrappers.EffectivePermissions permsA = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.TabVisibilityMeta tabA = new PermissionWrappers.TabVisibilityMeta('Account', 'DefaultOn');
        permsA.tabs.put('Account', tabA);
        
        // Create User B permissions (different visibility)
        PermissionWrappers.EffectivePermissions permsB = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.TabVisibilityMeta tabB = new PermissionWrappers.TabVisibilityMeta('Account', 'DefaultOff');
        permsB.tabs.put('Account', tabB);
        
        Test.startTest();
        PermissionWrappers.PermissionComparison comparison = PermissionDiffService.comparePermissions(
            permsA, permsB, 'User A', 'User B'
        );
        Test.stopTest();
        
        // Verify tab visibility differs
        System.assert(
            comparison.tabs.different.size() > 0,
            'Should have different tab visibility'
        );
    }
    
    /**
     * Test record type comparison
     */
    @isTest
    static void testCompareRecordTypes() {
        // Create User A permissions
        PermissionWrappers.EffectivePermissions permsA = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.RecordTypeMeta rtA = new PermissionWrappers.RecordTypeMeta('Account', 'Business');
        rtA.visible = true;
        rtA.isDefault = true;
        permsA.recordTypes.put('Account.Business', rtA);
        
        // Create User B permissions
        PermissionWrappers.EffectivePermissions permsB = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.RecordTypeMeta rtB = new PermissionWrappers.RecordTypeMeta('Account', 'Business');
        rtB.visible = true;
        rtB.isDefault = false;
        permsB.recordTypes.put('Account.Business', rtB);
        
        Test.startTest();
        PermissionWrappers.PermissionComparison comparison = PermissionDiffService.comparePermissions(
            permsA, permsB, 'User A', 'User B'
        );
        Test.stopTest();
        
        // Verify record type settings differ
        System.assert(
            comparison.recordTypes.different.size() > 0,
            'Should have different record type settings'
        );
    }
    
    /**
     * Test empty permissions comparison
     */
    @isTest
    static void testCompareEmptyPermissions() {
        PermissionWrappers.EffectivePermissions permsA = new PermissionWrappers.EffectivePermissions();
        PermissionWrappers.EffectivePermissions permsB = new PermissionWrappers.EffectivePermissions();
        
        Test.startTest();
        PermissionWrappers.PermissionComparison comparison = PermissionDiffService.comparePermissions(
            permsA, permsB, 'User A', 'User B'
        );
        Test.stopTest();
        
        // Verify no differences
        System.assertNotEquals(null, comparison, 'Comparison should not be null');
        System.assertEquals(0, comparison.objectPermissions.userAOnly.size(), 'Should have no differences');
        System.assertEquals(0, comparison.objectPermissions.userBOnly.size(), 'Should have no differences');
    }
}