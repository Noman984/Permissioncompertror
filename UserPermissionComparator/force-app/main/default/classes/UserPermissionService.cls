/**
 * @description Main service class for fetching and comparing user permissions
 * Aggregates permissions from Profile, Permission Sets, and Permission Set Groups
 * @author Salesforce Architect
 * @date 2025
 */
public with sharing class UserPermissionService {
    
    /**
     * Get effective permissions for a user (OPTIMIZED)
     * @param userId Salesforce User ID
     * @return EffectivePermissions wrapper with all merged permissions
     */
    @AuraEnabled(cacheable=false)
    public static PermissionWrappers.EffectivePermissions getUserPermissions(Id userId) {
        try {
            PermissionWrappers.EffectivePermissions effectivePerms = new PermissionWrappers.EffectivePermissions();
            
            // OPTIMIZATION: Get user, profile, and ALL permission set assignments in ONE query
            User userRecord = [
                SELECT Id, Name, ProfileId, Profile.Name,
                       (SELECT PermissionSetId, PermissionSetGroupId,
                               PermissionSet.Name, PermissionSet.Label, PermissionSet.IsOwnedByProfile,
                               PermissionSetGroup.DeveloperName
                        FROM PermissionSetAssignments
                        WHERE (PermissionSet.IsOwnedByProfile = false OR PermissionSetGroupId != null))
                FROM User
                WHERE Id = :userId
                WITH SECURITY_ENFORCED
                LIMIT 1
            ];
            
            // 1. Get Profile permissions (base permissions)
            getProfilePermissions(userRecord.ProfileId, effectivePerms);
            
            // 2. Collect all Permission Set IDs (including from groups) - OPTIMIZED
            Set<Id> permissionSetIds = new Set<Id>();
            Set<Id> psgIds = new Set<Id>();
            
            for (PermissionSetAssignment psa : userRecord.PermissionSetAssignments) {
                if (psa.PermissionSetId != null && psa.PermissionSet.IsOwnedByProfile == false) {
                    permissionSetIds.add(psa.PermissionSetId);
                }
                if (psa.PermissionSetGroupId != null) {
                    psgIds.add(psa.PermissionSetGroupId);
                }
            }
            
            // 3. Expand Permission Set Groups to individual Permission Sets
            if (!psgIds.isEmpty()) {
                for (PermissionSetGroupComponent comp : [
                    SELECT PermissionSetGroupId, PermissionSetId
                    FROM PermissionSetGroupComponent
                    WHERE PermissionSetGroupId IN :psgIds
                    WITH SECURITY_ENFORCED
                ]) {
                    permissionSetIds.add(comp.PermissionSetId);
                }
            }
            
            // 4. Aggregate permissions from all Permission Sets
            if (!permissionSetIds.isEmpty()) {
                getPermissionSetPermissions(permissionSetIds, effectivePerms);
            }
            
            return effectivePerms;
            
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching user permissions: ' + e.getMessage());
        }
    }
    
    /**
     * Get detailed user information with ALL available fields
     * @param userId User ID
     * @return User record with all relevant fields
     */
    @AuraEnabled(cacheable=false)
    public static User getUserDetails(Id userId) {
        try {
            return [
                SELECT Id, Name, Username, Email, IsActive, 
                       // Profile & License
                       Profile.Name, ProfileId,
                       Profile.UserLicense.Name, Profile.UserLicense.LicenseDefinitionKey,
                       Profile.UserLicense.UsedLicenses, Profile.UserLicense.TotalLicenses,
                       UserType,
                       
                       // Role & Hierarchy
                       UserRole.Name, UserRoleId,
                       Manager.Name, ManagerId,
                       
                       // Organization
                       Title, Department, Division, CompanyName,
                       
                       // Contact Information
                       Phone, MobilePhone, Fax, Extension,
                       Street, City, State, PostalCode, Country,
                       
                       // Locale & Language
                       LanguageLocaleKey, LocaleSidKey, TimeZoneSidKey,
                       EmailEncodingKey, DefaultCurrencyIsoCode,
                       
                       // Identity & Authentication
                       FederationIdentifier, Alias,
                       
                       // Activity & Dates
                       LastLoginDate, LastPasswordChangeDate,
                       CreatedDate, CreatedBy.Name,
                       LastModifiedDate, LastModifiedBy.Name,
                       
                       // Additional Info
                       AboutMe, CommunityNickname, Signature,
                       EmployeeNumber, CallCenterId,
                       
                       // Permissions (from Profile/PermSets - display only)
                       UserPermissionsCallCenterAutoLogin,
                       UserPermissionsMarketingUser,
                       UserPermissionsOfflineUser,
                       UserPermissionsSFContentUser,
                       UserPermissionsSupportUser,
                       UserPermissionsInteractionUser,
                       UserPermissionsKnowledgeUser
                FROM User
                WHERE Id = :userId
                LIMIT 1
            ];
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching user details: ' + e.getMessage());
        }
    }
    
    /**
     * Compare two users' permissions (OPTIMIZED)
     * @param userAId First user ID
     * @param userBId Second user ID
     * @return PermissionComparison with detailed diff
     */
    @AuraEnabled(cacheable=false)
    public static PermissionWrappers.PermissionComparison compareUsers(Id userAId, Id userBId) {
        try {
            // OPTIMIZATION: Fetch both users' information in ONE query
            Map<Id, User> userMap = new Map<Id, User>([
                SELECT Id, Name, Username, Email, IsActive, 
                       // Profile & License
                       Profile.Name, ProfileId,
                       Profile.UserLicense.Name, Profile.UserLicense.LicenseDefinitionKey,
                       Profile.UserLicense.UsedLicenses, Profile.UserLicense.TotalLicenses,
                       UserType,
                       
                       // Role & Hierarchy
                       UserRole.Name, UserRoleId,
                       Manager.Name, ManagerId,
                       
                       // Organization
                       Title, Department, Division, CompanyName,
                       
                       // Contact Information
                       Phone, MobilePhone, Fax, Extension,
                       Street, City, State, PostalCode, Country,
                       
                       // Locale & Language
                       LanguageLocaleKey, LocaleSidKey, TimeZoneSidKey,
                       EmailEncodingKey, DefaultCurrencyIsoCode,
                       
                       // Identity & Authentication
                       FederationIdentifier, Alias,
                       
                       // Activity & Dates
                       LastLoginDate, LastPasswordChangeDate,
                       CreatedDate, CreatedBy.Name,
                       LastModifiedDate, LastModifiedBy.Name,
                       
                       // Additional Info
                       AboutMe, CommunityNickname, Signature,
                       EmployeeNumber, CallCenterId,
                       
                       // Permissions (from Profile/PermSets - display only)
                       UserPermissionsCallCenterAutoLogin,
                       UserPermissionsMarketingUser,
                       UserPermissionsOfflineUser,
                       UserPermissionsSFContentUser,
                       UserPermissionsSupportUser,
                       UserPermissionsInteractionUser,
                       UserPermissionsKnowledgeUser,
                       
                       // NEW: Permission Set Assignments
                       (SELECT PermissionSet.Name, PermissionSet.Label, PermissionSet.Id,
                               PermissionSetGroup.DeveloperName, PermissionSetGroupId
                        FROM PermissionSetAssignments
                        WHERE PermissionSet.IsOwnedByProfile = false
                        ORDER BY PermissionSet.Name)
                FROM User
                WHERE Id IN :new Set<Id>{userAId, userBId}
                WITH SECURITY_ENFORCED
            ]);
            
            // OPTIMIZATION: Use bulk method to fetch permissions for both users at once
            Map<Id, PermissionWrappers.EffectivePermissions> permsMap = getBulkUserPermissions(
                new List<Id>{userAId, userBId}
            );
            
            PermissionWrappers.EffectivePermissions userAPerms = permsMap.get(userAId);
            PermissionWrappers.EffectivePermissions userBPerms = permsMap.get(userBId);
            
            // Compare permissions
            PermissionWrappers.PermissionComparison comparison = PermissionDiffService.comparePermissions(
                userAPerms,
                userBPerms,
                userMap.get(userAId).Name,
                userMap.get(userBId).Name
            );
            
            // Add user details to comparison
            comparison.userADetails = userMap.get(userAId);
            comparison.userBDetails = userMap.get(userBId);
            
            // NEW: Add group memberships
            addGroupMemberships(comparison, userAId, userBId);
            
            return comparison;
            
        } catch (Exception e) {
            throw new AuraHandledException('Error comparing users: ' + e.getMessage());
        }
    }
    
    /**
     * OPTIMIZATION: Bulkified method to get permissions for multiple users at once
     * @param userIds List of user IDs
     * @return Map of userId to their effective permissions
     */
    private static Map<Id, PermissionWrappers.EffectivePermissions> getBulkUserPermissions(List<Id> userIds) {
        Map<Id, PermissionWrappers.EffectivePermissions> result = new Map<Id, PermissionWrappers.EffectivePermissions>();
        
        // Initialize effective permissions for each user
        for (Id userId : userIds) {
            result.put(userId, new PermissionWrappers.EffectivePermissions());
        }
        
        // OPTIMIZATION: Fetch all users with their PSA in one query
        Map<Id, User> userMap = new Map<Id, User>([
            SELECT Id, ProfileId,
                   (SELECT PermissionSetId, PermissionSetGroupId,
                           PermissionSet.IsOwnedByProfile
                    FROM PermissionSetAssignments
                    WHERE (PermissionSet.IsOwnedByProfile = false OR PermissionSetGroupId != null))
            FROM User
            WHERE Id IN :userIds
            WITH SECURITY_ENFORCED
        ]);
        
        // Collect all ProfileIds and PermissionSetIds across all users
        Set<Id> allProfileIds = new Set<Id>();
        Set<Id> allPermSetIds = new Set<Id>();
        Set<Id> allPsgIds = new Set<Id>();
        
        // Map to track which permission sets belong to which user
        Map<Id, Set<Id>> userToPermSetIds = new Map<Id, Set<Id>>();
        
        for (Id userId : userIds) {
            User u = userMap.get(userId);
            allProfileIds.add(u.ProfileId);
            
            Set<Id> userPermSets = new Set<Id>();
            for (PermissionSetAssignment psa : u.PermissionSetAssignments) {
                if (psa.PermissionSetId != null && psa.PermissionSet.IsOwnedByProfile == false) {
                    userPermSets.add(psa.PermissionSetId);
                    allPermSetIds.add(psa.PermissionSetId);
                }
                if (psa.PermissionSetGroupId != null) {
                    allPsgIds.add(psa.PermissionSetGroupId);
                }
            }
            userToPermSetIds.put(userId, userPermSets);
        }
        
        // Get Profile Permission Sets
        Map<Id, Id> profileToPSMap = new Map<Id, Id>();
        for (PermissionSet ps : [
            SELECT Id, ProfileId
            FROM PermissionSet
            WHERE ProfileId IN :allProfileIds
            AND IsOwnedByProfile = true
            WITH SECURITY_ENFORCED
        ]) {
            profileToPSMap.put(ps.ProfileId, ps.Id);
            allPermSetIds.add(ps.Id);
        }
        
        // Expand Permission Set Groups
        if (!allPsgIds.isEmpty()) {
            for (PermissionSetGroupComponent comp : [
                SELECT PermissionSetGroupId, PermissionSetId
                FROM PermissionSetGroupComponent
                WHERE PermissionSetGroupId IN :allPsgIds
                WITH SECURITY_ENFORCED
            ]) {
                allPermSetIds.add(comp.PermissionSetId);
                // Add to all users who have this PSG
                for (Id userId : userIds) {
                    User u = userMap.get(userId);
                    for (PermissionSetAssignment psa : u.PermissionSetAssignments) {
                        if (psa.PermissionSetGroupId == comp.PermissionSetGroupId) {
                            userToPermSetIds.get(userId).add(comp.PermissionSetId);
                        }
                    }
                }
            }
        }
        
        // Add profile permission sets to each user's set
        for (Id userId : userIds) {
            Id profilePS = profileToPSMap.get(userMap.get(userId).ProfileId);
            if (profilePS != null) {
                userToPermSetIds.get(userId).add(profilePS);
            }
        }
        
        // OPTIMIZATION: Fetch ALL permissions for ALL permission sets in bulk
        Map<Id, List<ObjectPermissions>> permSetToObjPerms = new Map<Id, List<ObjectPermissions>>();
        Map<Id, List<FieldPermissions>> permSetToFieldPerms = new Map<Id, List<FieldPermissions>>();
        Map<Id, PermissionSet> permSetDetails = new Map<Id, PermissionSet>();
        
        // Query all object permissions
        for (ObjectPermissions op : [
            SELECT ParentId, SObjectType, PermissionsRead, PermissionsCreate,
                   PermissionsEdit, PermissionsDelete, PermissionsViewAllRecords,
                   PermissionsModifyAllRecords
            FROM ObjectPermissions
            WHERE ParentId IN :allPermSetIds
            WITH SECURITY_ENFORCED
            LIMIT 10000
        ]) {
            if (!permSetToObjPerms.containsKey(op.ParentId)) {
                permSetToObjPerms.put(op.ParentId, new List<ObjectPermissions>());
            }
            permSetToObjPerms.get(op.ParentId).add(op);
        }
        
        // Query all field permissions
        for (FieldPermissions fp : [
            SELECT ParentId, SObjectType, Field, PermissionsRead, PermissionsEdit
            FROM FieldPermissions
            WHERE ParentId IN :allPermSetIds
            WITH SECURITY_ENFORCED
            LIMIT 50000
        ]) {
            if (!permSetToFieldPerms.containsKey(fp.ParentId)) {
                permSetToFieldPerms.put(fp.ParentId, new List<FieldPermissions>());
            }
            permSetToFieldPerms.get(fp.ParentId).add(fp);
        }
        
        // Query permission set system permissions
        for (PermissionSet ps : [
            SELECT Id, PermissionsModifyAllData, PermissionsViewAllData,
                   PermissionsManageUsers, PermissionsEditTask, PermissionsEditEvent,
                   PermissionsViewSetup, PermissionsModifyMetadata,
                   PermissionsManageInternalUsers, PermissionsManagePasswordPolicies,
                   PermissionsManageLoginAccessPolicies, PermissionsViewAllUsers,
                   PermissionsManageRoles, PermissionsManageSharing,
                   PermissionsApiEnabled, PermissionsBulkApiHardDelete,
                   PermissionsAssignPermissionSets, PermissionsManageDataIntegrations,
                   PermissionsDistributeFromPersWksp, PermissionsManageCertificates
            FROM PermissionSet
            WHERE Id IN :allPermSetIds
            WITH SECURITY_ENFORCED
        ]) {
            permSetDetails.put(ps.Id, ps);
        }
        
        // Now assign permissions to each user
        for (Id userId : userIds) {
            PermissionWrappers.EffectivePermissions userPerms = result.get(userId);
            Set<Id> userPermSets = userToPermSetIds.get(userId);
            
            if (userPermSets != null) {
                for (Id psId : userPermSets) {
                    // Add object permissions
                    if (permSetToObjPerms.containsKey(psId)) {
                        for (ObjectPermissions op : permSetToObjPerms.get(psId)) {
                            String objName = op.SObjectType;
                            if (!userPerms.objectPermissions.containsKey(objName)) {
                                userPerms.objectPermissions.put(objName, new PermissionWrappers.ObjectPermissionMeta(objName));
                            }
                            PermissionWrappers.ObjectPermissionMeta existing = userPerms.objectPermissions.get(objName);
                            PermissionWrappers.ObjectPermissionMeta newPerm = new PermissionWrappers.ObjectPermissionMeta(objName);
                            newPerm.allowRead = op.PermissionsRead;
                            newPerm.allowCreate = op.PermissionsCreate;
                            newPerm.allowEdit = op.PermissionsEdit;
                            newPerm.allowDelete = op.PermissionsDelete;
                            newPerm.viewAllRecords = op.PermissionsViewAllRecords;
                            newPerm.modifyAllRecords = op.PermissionsModifyAllRecords;
                            existing.mergeWith(newPerm);
                        }
                    }
                    
                    // Add field permissions
                    if (permSetToFieldPerms.containsKey(psId)) {
                        for (FieldPermissions fp : permSetToFieldPerms.get(psId)) {
                            String fullFieldName = fp.SObjectType + '.' + fp.Field;
                            if (!userPerms.fieldPermissions.containsKey(fullFieldName)) {
                                userPerms.fieldPermissions.put(fullFieldName, new PermissionWrappers.FieldPermissionMeta(fp.SObjectType, fp.Field));
                            }
                            PermissionWrappers.FieldPermissionMeta existing = userPerms.fieldPermissions.get(fullFieldName);
                            PermissionWrappers.FieldPermissionMeta newPerm = new PermissionWrappers.FieldPermissionMeta(fp.SObjectType, fp.Field);
                            newPerm.allowRead = fp.PermissionsRead;
                            newPerm.allowEdit = fp.PermissionsEdit;
                            existing.mergeWith(newPerm);
                        }
                    }
                    
                    // Add system permissions
                    if (permSetDetails.containsKey(psId)) {
                        PermissionSet ps = permSetDetails.get(psId);
                        mergeSystemPermissionsForUser(userPerms, ps);
                    }
                }
            }
        }
        
        return result;
    }
    
    /**
     * Helper method to merge system permissions
     */
    private static void mergeSystemPermissionsForUser(
        PermissionWrappers.EffectivePermissions perms,
        PermissionSet ps
    ) {
        mergeSystemPermission(perms, 'ModifyAllData', ps.PermissionsModifyAllData);
        mergeSystemPermission(perms, 'ViewAllData', ps.PermissionsViewAllData);
        mergeSystemPermission(perms, 'ManageUsers', ps.PermissionsManageUsers);
        mergeSystemPermission(perms, 'EditTask', ps.PermissionsEditTask);
        mergeSystemPermission(perms, 'EditEvent', ps.PermissionsEditEvent);
        mergeSystemPermission(perms, 'ViewSetup', ps.PermissionsViewSetup);
        mergeSystemPermission(perms, 'ModifyMetadata', ps.PermissionsModifyMetadata);
        mergeSystemPermission(perms, 'ManageInternalUsers', ps.PermissionsManageInternalUsers);
        mergeSystemPermission(perms, 'ManagePasswordPolicies', ps.PermissionsManagePasswordPolicies);
        mergeSystemPermission(perms, 'ManageLoginAccessPolicies', ps.PermissionsManageLoginAccessPolicies);
        mergeSystemPermission(perms, 'ViewAllUsers', ps.PermissionsViewAllUsers);
        mergeSystemPermission(perms, 'ManageRoles', ps.PermissionsManageRoles);
        mergeSystemPermission(perms, 'ManageSharing', ps.PermissionsManageSharing);
        mergeSystemPermission(perms, 'ApiEnabled', ps.PermissionsApiEnabled);
        mergeSystemPermission(perms, 'BulkApiHardDelete', ps.PermissionsBulkApiHardDelete);
        mergeSystemPermission(perms, 'AssignPermissionSets', ps.PermissionsAssignPermissionSets);
        mergeSystemPermission(perms, 'ManageDataIntegrations', ps.PermissionsManageDataIntegrations);
        mergeSystemPermission(perms, 'DistributeFromPersWksp', ps.PermissionsDistributeFromPersWksp);
        mergeSystemPermission(perms, 'ManageCertificates', ps.PermissionsManageCertificates);
        
        // Store as UserPermission structure as well
        addUserPermissionIfEnabled(perms, 'ModifyAllData', ps.PermissionsModifyAllData);
        addUserPermissionIfEnabled(perms, 'ViewAllData', ps.PermissionsViewAllData);
        addUserPermissionIfEnabled(perms, 'ManageUsers', ps.PermissionsManageUsers);
        addUserPermissionIfEnabled(perms, 'ViewSetup', ps.PermissionsViewSetup);
        addUserPermissionIfEnabled(perms, 'ModifyMetadata', ps.PermissionsModifyMetadata);
        addUserPermissionIfEnabled(perms, 'ApiEnabled', ps.PermissionsApiEnabled);
    }
    
    /**
     * Get profile-based permissions
     */
    private static void getProfilePermissions(
        Id profileId,
        PermissionWrappers.EffectivePermissions effectivePerms
    ) {
        // Note: Direct Profile permission queries are limited in Salesforce
        // We primarily get permissions through the Profile's associated Permission Set
        
        // Query the Permission Set that corresponds to this Profile
        List<PermissionSet> profilePS = [
            SELECT Id, Name, ProfileId
            FROM PermissionSet
            WHERE ProfileId = :profileId
            AND IsOwnedByProfile = true
            LIMIT 1
        ];
        
        if (!profilePS.isEmpty()) {
            Set<Id> psIds = new Set<Id>{ profilePS[0].Id };
            getPermissionSetPermissions(psIds, effectivePerms);
        }
    }
    
    /**
     * Get permissions from Permission Sets (OPTIMIZED)
     */
    private static void getPermissionSetPermissions(
        Set<Id> permissionSetIds,
        PermissionWrappers.EffectivePermissions effectivePerms
    ) {
        // OPTIMIZATION: Added LIMIT and WITH SECURITY_ENFORCED
        // 1. Object Permissions
        List<ObjectPermissions> objPerms = [
            SELECT ParentId, SObjectType, PermissionsRead, PermissionsCreate,
                   PermissionsEdit, PermissionsDelete, PermissionsViewAllRecords,
                   PermissionsModifyAllRecords
            FROM ObjectPermissions
            WHERE ParentId IN :permissionSetIds
            WITH SECURITY_ENFORCED
            LIMIT 10000
        ];
        
        for (ObjectPermissions op : objPerms) {
            String objName = op.SObjectType;
            
            if (!effectivePerms.objectPermissions.containsKey(objName)) {
                effectivePerms.objectPermissions.put(objName, new PermissionWrappers.ObjectPermissionMeta(objName));
            }
            
            PermissionWrappers.ObjectPermissionMeta existing = effectivePerms.objectPermissions.get(objName);
            PermissionWrappers.ObjectPermissionMeta newPerm = new PermissionWrappers.ObjectPermissionMeta(objName);
            newPerm.allowRead = op.PermissionsRead;
            newPerm.allowCreate = op.PermissionsCreate;
            newPerm.allowEdit = op.PermissionsEdit;
            newPerm.allowDelete = op.PermissionsDelete;
            newPerm.viewAllRecords = op.PermissionsViewAllRecords;
            newPerm.modifyAllRecords = op.PermissionsModifyAllRecords;
            
            existing.mergeWith(newPerm);
        }
        
        // 2. Field Permissions (OPTIMIZED with LIMIT)
        List<FieldPermissions> fieldPerms = [
            SELECT ParentId, SObjectType, Field, PermissionsRead, PermissionsEdit
            FROM FieldPermissions
            WHERE ParentId IN :permissionSetIds
            WITH SECURITY_ENFORCED
            LIMIT 50000
        ];
        
        for (FieldPermissions fp : fieldPerms) {
            String fullFieldName = fp.SObjectType + '.' + fp.Field;
            
            if (!effectivePerms.fieldPermissions.containsKey(fullFieldName)) {
                effectivePerms.fieldPermissions.put(
                    fullFieldName,
                    new PermissionWrappers.FieldPermissionMeta(fp.SObjectType, fp.Field)
                );
            }
            
            PermissionWrappers.FieldPermissionMeta existing = effectivePerms.fieldPermissions.get(fullFieldName);
            PermissionWrappers.FieldPermissionMeta newPerm = new PermissionWrappers.FieldPermissionMeta(fp.SObjectType, fp.Field);
            newPerm.allowRead = fp.PermissionsRead;
            newPerm.allowEdit = fp.PermissionsEdit;
            
            existing.mergeWith(newPerm);
        }
        
        // 3. Setup Entity Access (Apex Classes, Pages, etc.) - OPTIMIZED
        List<SetupEntityAccess> setupAccess = [
            SELECT ParentId, SetupEntityId, SetupEntityType
            FROM SetupEntityAccess
            WHERE ParentId IN :permissionSetIds
            AND SetupEntityType IN ('ApexClass', 'ApexPage')
            WITH SECURITY_ENFORCED
            LIMIT 5000
        ];
        
        // Get Apex class names
        Set<Id> apexClassIds = new Set<Id>();
        for (SetupEntityAccess sea : setupAccess) {
            if (sea.SetupEntityType == 'ApexClass') {
                apexClassIds.add(sea.SetupEntityId);
            }
        }
        
        if (!apexClassIds.isEmpty()) {
            Map<Id, ApexClass> apexClassMap = new Map<Id, ApexClass>([
                SELECT Id, Name
                FROM ApexClass
                WHERE Id IN :apexClassIds
                WITH SECURITY_ENFORCED
                LIMIT 5000
            ]);
            
            for (SetupEntityAccess sea : setupAccess) {
                if (sea.SetupEntityType == 'ApexClass' && apexClassMap.containsKey(sea.SetupEntityId)) {
                    String className = apexClassMap.get(sea.SetupEntityId).Name;
                    if (!effectivePerms.apexAccess.containsKey(className)) {
                        effectivePerms.apexAccess.put(className, new PermissionWrappers.ApexAccessMeta(className, true));
                    }
                }
            }
        }
        
        // 4. Permission Set Permissions (System/User Permissions)
        List<PermissionSet> permSets = [
            SELECT Id, Name,
                   PermissionsModifyAllData, PermissionsViewAllData,
                   PermissionsManageUsers, PermissionsEditTask, PermissionsEditEvent,
                   PermissionsViewSetup, PermissionsModifyMetadata,
                   PermissionsManageInternalUsers, PermissionsManagePasswordPolicies,
                   PermissionsManageLoginAccessPolicies, PermissionsViewAllUsers,
                   PermissionsManageRoles, PermissionsManageSharing,
                   PermissionsApiEnabled, PermissionsBulkApiHardDelete,
                   PermissionsAssignPermissionSets, PermissionsManageDataIntegrations,
                   PermissionsDistributeFromPersWksp, PermissionsManageCertificates
            FROM PermissionSet
            WHERE Id IN :permissionSetIds
        ];
        
        for (PermissionSet ps : permSets) {
            // Merge system permissions using OR logic (most permissive wins)
            mergeSystemPermission(effectivePerms, 'ModifyAllData', ps.PermissionsModifyAllData);
            mergeSystemPermission(effectivePerms, 'ViewAllData', ps.PermissionsViewAllData);
            mergeSystemPermission(effectivePerms, 'ManageUsers', ps.PermissionsManageUsers);
            mergeSystemPermission(effectivePerms, 'EditTask', ps.PermissionsEditTask);
            mergeSystemPermission(effectivePerms, 'EditEvent', ps.PermissionsEditEvent);
            mergeSystemPermission(effectivePerms, 'ViewSetup', ps.PermissionsViewSetup);
            mergeSystemPermission(effectivePerms, 'ModifyMetadata', ps.PermissionsModifyMetadata);
            mergeSystemPermission(effectivePerms, 'ManageInternalUsers', ps.PermissionsManageInternalUsers);
            mergeSystemPermission(effectivePerms, 'ManagePasswordPolicies', ps.PermissionsManagePasswordPolicies);
            mergeSystemPermission(effectivePerms, 'ManageLoginAccessPolicies', ps.PermissionsManageLoginAccessPolicies);
            mergeSystemPermission(effectivePerms, 'ViewAllUsers', ps.PermissionsViewAllUsers);
            mergeSystemPermission(effectivePerms, 'ManageRoles', ps.PermissionsManageRoles);
            mergeSystemPermission(effectivePerms, 'ManageSharing', ps.PermissionsManageSharing);
            mergeSystemPermission(effectivePerms, 'ApiEnabled', ps.PermissionsApiEnabled);
            mergeSystemPermission(effectivePerms, 'BulkApiHardDelete', ps.PermissionsBulkApiHardDelete);
            mergeSystemPermission(effectivePerms, 'AssignPermissionSets', ps.PermissionsAssignPermissionSets);
            mergeSystemPermission(effectivePerms, 'ManageDataIntegrations', ps.PermissionsManageDataIntegrations);
            mergeSystemPermission(effectivePerms, 'DistributeFromPersWksp', ps.PermissionsDistributeFromPersWksp);
            mergeSystemPermission(effectivePerms, 'ManageCertificates', ps.PermissionsManageCertificates);
            
            // Store as UserPermission structure as well
            addUserPermissionIfEnabled(effectivePerms, 'ModifyAllData', ps.PermissionsModifyAllData);
            addUserPermissionIfEnabled(effectivePerms, 'ViewAllData', ps.PermissionsViewAllData);
            addUserPermissionIfEnabled(effectivePerms, 'ManageUsers', ps.PermissionsManageUsers);
            addUserPermissionIfEnabled(effectivePerms, 'ViewSetup', ps.PermissionsViewSetup);
            addUserPermissionIfEnabled(effectivePerms, 'ModifyMetadata', ps.PermissionsModifyMetadata);
            addUserPermissionIfEnabled(effectivePerms, 'ApiEnabled', ps.PermissionsApiEnabled);
        }
        
        // 5. Tab visibility - would require additional metadata queries
        // Simplified: We're not fetching tab visibility via SOQL as it's complex
        // In production, you'd use Tooling API or Metadata API
    }
    
    /**
     * Helper to merge system permissions using OR logic
     */
    private static void mergeSystemPermission(
        PermissionWrappers.EffectivePermissions effectivePerms,
        String permName,
        Boolean value
    ) {
        Boolean existing = effectivePerms.systemPermissions.get(permName) == true;
        effectivePerms.systemPermissions.put(permName, existing || value);
    }
    
    /**
     * Helper to add user permission if enabled
     */
    private static void addUserPermissionIfEnabled(
        PermissionWrappers.EffectivePermissions effectivePerms,
        String permName,
        Boolean enabled
    ) {
        if (enabled) {
            if (!effectivePerms.userPermissions.containsKey(permName)) {
                effectivePerms.userPermissions.put(permName, new PermissionWrappers.UserPermissionMeta(permName, true));
            } else {
                effectivePerms.userPermissions.get(permName).enabled = true;
            }
        }
    }
    
    /**
     * NEW: Add group memberships to comparison
     */
    private static void addGroupMemberships(
        PermissionWrappers.PermissionComparison comparison,
        Id userAId,
        Id userBId
    ) {
        try {
            // Query group memberships for both users
            List<GroupMember> groupMembers = [
                SELECT Id, UserOrGroupId, GroupId, Group.Name, Group.Type
                FROM GroupMember
                WHERE UserOrGroupId IN :new Set<Id>{userAId, userBId}
                AND Group.Type IN ('Regular', 'Queue')
                WITH SECURITY_ENFORCED
                ORDER BY Group.Name
            ];
            
            // Separate by user
            List<String> userAGroups = new List<String>();
            List<String> userBGroups = new List<String>();
            List<String> userAQueues = new List<String>();
            List<String> userBQueues = new List<String>();
            
            for (GroupMember gm : groupMembers) {
                String groupName = gm.Group.Name;
                if (gm.Group.Type == 'Queue') {
                    if (gm.UserOrGroupId == userAId) {
                        userAQueues.add(groupName);
                    } else {
                        userBQueues.add(groupName);
                    }
                } else {
                    if (gm.UserOrGroupId == userAId) {
                        userAGroups.add(groupName);
                    } else {
                        userBGroups.add(groupName);
                    }
                }
            }
            
            // Store in comparison (we'll add these properties to User object dynamically)
            comparison.userADetails.put('PublicGroups__c', String.join(userAGroups, ', '));
            comparison.userADetails.put('QueueMemberships__c', String.join(userAQueues, ', '));
            comparison.userBDetails.put('PublicGroups__c', String.join(userBGroups, ', '));
            comparison.userBDetails.put('QueueMemberships__c', String.join(userBQueues, ', '));
            
        } catch (Exception e) {
            // Non-critical, log and continue
            System.debug('Error fetching group memberships: ' + e.getMessage());
        }
    }
    
    /**
     * Get user list for selection (helper method)
     * @param searchTerm Search string for filtering users
     * @return List of users matching search criteria
     */
    @AuraEnabled(cacheable=true)
    public static List<User> searchUsers(String searchTerm) {
        String searchPattern = '%' + searchTerm + '%';
        return [
            SELECT Id, Name, Username, Email, Profile.Name
            FROM User
            WHERE IsActive = true
            AND (Name LIKE :searchPattern OR Username LIKE :searchPattern)
            ORDER BY Name
            LIMIT 50
        ];
    }
    
    /**
     * Get summary statistics for a user's permissions
     * @param userId User ID
     * @return Map with permission counts
     */
    @AuraEnabled(cacheable=false)
    public static Map<String, Integer> getPermissionSummary(Id userId) {
        try {
            PermissionWrappers.EffectivePermissions perms = getUserPermissions(userId);
            
            Map<String, Integer> summary = new Map<String, Integer>();
            summary.put('objectPermissions', perms.objectPermissions.size());
            summary.put('fieldPermissions', perms.fieldPermissions.size());
            summary.put('userPermissions', perms.userPermissions.size());
            summary.put('systemPermissions', perms.systemPermissions.size());
            summary.put('apexAccess', perms.apexAccess.size());
            summary.put('tabs', perms.tabs.size());
            summary.put('recordTypes', perms.recordTypes.size());
            
            return summary;
            
        } catch (Exception e) {
            throw new AuraHandledException('Error getting permission summary: ' + e.getMessage());
        }
    }
}