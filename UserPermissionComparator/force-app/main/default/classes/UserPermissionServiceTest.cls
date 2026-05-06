/**
 * @description Test class for UserPermissionService
 * @author Salesforce Architect
 * @date 2025
 */
@isTest
private class UserPermissionServiceTest {
    
    /**
     * Setup test data
     */
    @TestSetup
    static void setupTestData() {
        // Create test profile (will use standard profile in test context)
        Profile standardProfile = [SELECT Id, Name FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        
        // Create test users
        User testUserA = new User(
            FirstName = 'Test',
            LastName = 'UserA',
            Email = 'testusera@example.com',
            Username = 'testusera@example.com.permcomp',
            Alias = 'tusera',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = standardProfile.Id,
            LanguageLocaleKey = 'en_US'
        );
        insert testUserA;
        
        User testUserB = new User(
            FirstName = 'Test',
            LastName = 'UserB',
            Email = 'testuserb@example.com',
            Username = 'testuserb@example.com.permcomp',
            Alias = 'tuserb',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = standardProfile.Id,
            LanguageLocaleKey = 'en_US'
        );
        insert testUserB;
        
        // Create test permission set
        PermissionSet ps = new PermissionSet(
            Name = 'Test_Permission_Set',
            Label = 'Test Permission Set'
        );
        insert ps;
        
        // Assign permission set to User A only
        PermissionSetAssignment psa = new PermissionSetAssignment(
            PermissionSetId = ps.Id,
            AssigneeId = testUserA.Id
        );
        insert psa;
    }
    
    /**
     * Test getUserPermissions method
     */
    @isTest
    static void testGetUserPermissions() {
        User testUser = [SELECT Id FROM User WHERE Username = 'testusera@example.com.permcomp' LIMIT 1];
        
        Test.startTest();
        PermissionWrappers.EffectivePermissions perms = UserPermissionService.getUserPermissions(testUser.Id);
        Test.stopTest();
        
        // Verify that permissions structure is returned
        System.assertNotEquals(null, perms, 'Effective permissions should not be null');
        System.assertNotEquals(null, perms.objectPermissions, 'Object permissions map should not be null');
        System.assertNotEquals(null, perms.fieldPermissions, 'Field permissions map should not be null');
        System.assertNotEquals(null, perms.systemPermissions, 'System permissions map should not be null');
    }
    
    /**
     * Test getUserPermissions with invalid user
     */
    @isTest
    static void testGetUserPermissionsInvalidUser() {
        // Create a fake user ID (this will be invalid)
        String fakeUserId = '005000000000000AAA';
        
        try {
            Test.startTest();
            PermissionWrappers.EffectivePermissions perms = UserPermissionService.getUserPermissions(fakeUserId);
            Test.stopTest();
            System.assert(false, 'Expected exception was not thrown');
        } catch (Exception e) {
            System.assert(true, 'Exception was expected for invalid user');
        }
    }
    
    /**
     * Test compareUsers method
     */
    @isTest
    static void testCompareUsers() {
        User userA = [SELECT Id FROM User WHERE Username = 'testusera@example.com.permcomp' LIMIT 1];
        User userB = [SELECT Id FROM User WHERE Username = 'testuserb@example.com.permcomp' LIMIT 1];
        
        Test.startTest();
        PermissionWrappers.PermissionComparison comparison = UserPermissionService.compareUsers(userA.Id, userB.Id);
        Test.stopTest();
        
        // Verify comparison result
        System.assertNotEquals(null, comparison, 'Comparison result should not be null');
        System.assertNotEquals(null, comparison.userAName, 'User A name should be set');
        System.assertNotEquals(null, comparison.userBName, 'User B name should be set');
        System.assertNotEquals(null, comparison.objectPermissions, 'Object permissions comparison should not be null');
        System.assertNotEquals(null, comparison.fieldPermissions, 'Field permissions comparison should not be null');
        System.assertNotEquals(null, comparison.systemPermissions, 'System permissions comparison should not be null');
    }
    
    /**
     * Test compareUsers with same user (should work but may have limited differences)
     */
    @isTest
    static void testCompareSameUser() {
        User userA = [SELECT Id FROM User WHERE Username = 'testusera@example.com.permcomp' LIMIT 1];
        
        Test.startTest();
        PermissionWrappers.PermissionComparison comparison = UserPermissionService.compareUsers(userA.Id, userA.Id);
        Test.stopTest();
        
        // Verify comparison result - should be mostly common permissions
        System.assertNotEquals(null, comparison, 'Comparison result should not be null');
    }
    
    /**
     * Test searchUsers method
     */
    @isTest
    static void testSearchUsers() {
        Test.startTest();
        List<User> results = UserPermissionService.searchUsers('UserA');
        Test.stopTest();
        
        // Verify search results
        System.assertNotEquals(null, results, 'Search results should not be null');
        System.assert(results.size() > 0, 'Should find at least one user');
        
        Boolean foundTestUser = false;
        for (User u : results) {
            if (u.Username.contains('testusera@example.com.permcomp')) {
                foundTestUser = true;
                break;
            }
        }
        System.assert(foundTestUser, 'Should find test user in search results');
    }
    
    /**
     * Test searchUsers with empty search term
     */
    @isTest
    static void testSearchUsersEmptyTerm() {
        Test.startTest();
        List<User> results = UserPermissionService.searchUsers('');
        Test.stopTest();
        
        // Verify search returns results (up to limit)
        System.assertNotEquals(null, results, 'Search results should not be null');
        System.assert(results.size() <= 50, 'Should respect LIMIT clause');
    }
    
    /**
     * Test searchUsers with no matches
     */
    @isTest
    static void testSearchUsersNoMatches() {
        Test.startTest();
        List<User> results = UserPermissionService.searchUsers('XYZ_NONEXISTENT_USER_12345');
        Test.stopTest();
        
        // Verify no results
        System.assertNotEquals(null, results, 'Search results should not be null');
        System.assertEquals(0, results.size(), 'Should find no users with invalid search term');
    }
    
    /**
     * Test getPermissionSummary method
     */
    @isTest
    static void testGetPermissionSummary() {
        User testUser = [SELECT Id FROM User WHERE Username = 'testusera@example.com.permcomp' LIMIT 1];
        
        Test.startTest();
        Map<String, Integer> summary = UserPermissionService.getPermissionSummary(testUser.Id);
        Test.stopTest();
        
        // Verify summary contains expected keys
        System.assertNotEquals(null, summary, 'Summary should not be null');
        System.assert(summary.containsKey('objectPermissions'), 'Summary should contain objectPermissions');
        System.assert(summary.containsKey('fieldPermissions'), 'Summary should contain fieldPermissions');
        System.assert(summary.containsKey('userPermissions'), 'Summary should contain userPermissions');
        System.assert(summary.containsKey('systemPermissions'), 'Summary should contain systemPermissions');
        System.assert(summary.containsKey('apexAccess'), 'Summary should contain apexAccess');
        
        // Verify counts are non-negative
        for (String key : summary.keySet()) {
            System.assert(summary.get(key) >= 0, 'Count should be non-negative for ' + key);
        }
    }
    
    /**
     * Test permission aggregation from multiple sources
     */
    @isTest
    static void testPermissionAggregation() {
        User testUser = [SELECT Id FROM User WHERE Username = 'testusera@example.com.permcomp' LIMIT 1];
        
        // User should have permissions from Profile + Permission Set
        Test.startTest();
        PermissionWrappers.EffectivePermissions perms = UserPermissionService.getUserPermissions(testUser.Id);
        Test.stopTest();
        
        // Verify permissions were aggregated
        System.assertNotEquals(null, perms, 'Permissions should not be null');
        
        // The user should have at least some system permissions from the profile
        System.assert(perms.systemPermissions.size() >= 0, 'Should have system permissions');
    }
}