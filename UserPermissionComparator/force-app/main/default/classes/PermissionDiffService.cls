/**
 * @description Service class to compare two users' effective permissions and generate diff
 * @author Salesforce Architect
 * @date 2025
 */
public with sharing class PermissionDiffService {
    
    /**
     * Compare two users' effective permissions
     * @param userAPerms User A's effective permissions
     * @param userBPerms User B's effective permissions
     * @param userAName User A's name
     * @param userBName User B's name
     * @return PermissionComparison with detailed differences
     */
    public static PermissionWrappers.PermissionComparison comparePermissions(
        PermissionWrappers.EffectivePermissions userAPerms,
        PermissionWrappers.EffectivePermissions userBPerms,
        String userAName,
        String userBName
    ) {
        PermissionWrappers.PermissionComparison comparison = new PermissionWrappers.PermissionComparison();
        comparison.userAName = userAName;
        comparison.userBName = userBName;
        
        // Compare each permission category
        comparison.objectPermissions = compareObjectPermissions(userAPerms.objectPermissions, userBPerms.objectPermissions);
        comparison.fieldPermissions = compareFieldPermissions(userAPerms.fieldPermissions, userBPerms.fieldPermissions);
        comparison.userPermissions = compareUserPermissions(userAPerms.userPermissions, userBPerms.userPermissions);
        comparison.systemPermissions = compareSystemPermissions(userAPerms.systemPermissions, userBPerms.systemPermissions);
        comparison.apexAccess = compareApexAccess(userAPerms.apexAccess, userBPerms.apexAccess);
        comparison.tabs = compareTabs(userAPerms.tabs, userBPerms.tabs);
        comparison.recordTypes = compareRecordTypes(userAPerms.recordTypes, userBPerms.recordTypes);
        
        return comparison;
    }
    
    /**
     * Compare object permissions
     */
    private static PermissionWrappers.ComparisonDetail compareObjectPermissions(
        Map<String, PermissionWrappers.ObjectPermissionMeta> userAObjs,
        Map<String, PermissionWrappers.ObjectPermissionMeta> userBObjs
    ) {
        PermissionWrappers.ComparisonDetail detail = new PermissionWrappers.ComparisonDetail();
        Set<String> allObjects = new Set<String>();
        allObjects.addAll(userAObjs.keySet());
        allObjects.addAll(userBObjs.keySet());
        
        for (String objName : allObjects) {
            PermissionWrappers.ObjectPermissionMeta permA = userAObjs.get(objName);
            PermissionWrappers.ObjectPermissionMeta permB = userBObjs.get(objName);
            
            if (permA != null && permB == null) {
                // User A only
                detail.userAOnly.add(createObjectComparisonItem(objName, permA, null, 'Source User Only'));
            } else if (permA == null && permB != null) {
                // User B only
                detail.userBOnly.add(createObjectComparisonItem(objName, null, permB, 'Target User Only'));
            } else if (permA != null && permB != null) {
                // Both have access - check if permissions differ
                if (objectPermissionsEqual(permA, permB)) {
                    detail.common.add(createObjectComparisonItem(objName, permA, permB, 'Common'));
                } else {
                    detail.different.add(createObjectComparisonItem(objName, permA, permB, 'Different'));
                }
            }
        }
        
        return detail;
    }
    
    /**
     * Create comparison item for object permissions
     */
    private static PermissionWrappers.ComparisonItem createObjectComparisonItem(
        String objName,
        PermissionWrappers.ObjectPermissionMeta permA,
        PermissionWrappers.ObjectPermissionMeta permB,
        String status
    ) {
        PermissionWrappers.ComparisonItem item = new PermissionWrappers.ComparisonItem(objName, status);
        item.category = 'Object';
        
        String valueA = formatObjectPermissions(permA);
        String valueB = formatObjectPermissions(permB);
        
        item.userAValue = valueA;
        item.userBValue = valueB;
        
        // Add detailed breakdown
        if (permA != null) {
            item.details.put('userA', new Map<String, Boolean>{
                'Read' => permA.allowRead,
                'Create' => permA.allowCreate,
                'Edit' => permA.allowEdit,
                'Delete' => permA.allowDelete,
                'View All' => permA.viewAllRecords,
                'Modify All' => permA.modifyAllRecords
            });
        }
        if (permB != null) {
            item.details.put('userB', new Map<String, Boolean>{
                'Read' => permB.allowRead,
                'Create' => permB.allowCreate,
                'Edit' => permB.allowEdit,
                'Delete' => permB.allowDelete,
                'View All' => permB.viewAllRecords,
                'Modify All' => permB.modifyAllRecords
            });
        }
        
        return item;
    }
    
    /**
     * Format object permissions as string
     */
    private static String formatObjectPermissions(PermissionWrappers.ObjectPermissionMeta perm) {
        if (perm == null) { return 'None'; }
        
        List<String> perms = new List<String>();
        if (perm.allowRead) { perms.add('Read'); }
        if (perm.allowCreate) { perms.add('Create'); }
        if (perm.allowEdit) { perms.add('Edit'); }
        if (perm.allowDelete) { perms.add('Delete'); }
        if (perm.viewAllRecords) { perms.add('View All'); }
        if (perm.modifyAllRecords) { perms.add('Modify All'); }
        
        return perms.isEmpty() ? 'None' : String.join(perms, ', ');
    }
    
    /**
     * Check if object permissions are equal
     */
    private static Boolean objectPermissionsEqual(
        PermissionWrappers.ObjectPermissionMeta permA,
        PermissionWrappers.ObjectPermissionMeta permB
    ) {
        return permA.allowRead == permB.allowRead &&
               permA.allowCreate == permB.allowCreate &&
               permA.allowEdit == permB.allowEdit &&
               permA.allowDelete == permB.allowDelete &&
               permA.viewAllRecords == permB.viewAllRecords &&
               permA.modifyAllRecords == permB.modifyAllRecords;
    }
    
    /**
     * Compare field permissions
     */
    private static PermissionWrappers.ComparisonDetail compareFieldPermissions(
        Map<String, PermissionWrappers.FieldPermissionMeta> userAFields,
        Map<String, PermissionWrappers.FieldPermissionMeta> userBFields
    ) {
        PermissionWrappers.ComparisonDetail detail = new PermissionWrappers.ComparisonDetail();
        Set<String> allFields = new Set<String>();
        allFields.addAll(userAFields.keySet());
        allFields.addAll(userBFields.keySet());
        
        for (String fieldName : allFields) {
            PermissionWrappers.FieldPermissionMeta permA = userAFields.get(fieldName);
            PermissionWrappers.FieldPermissionMeta permB = userBFields.get(fieldName);
            
            if (permA != null && permB == null) {
                detail.userAOnly.add(createFieldComparisonItem(fieldName, permA, null, 'Source User Only'));
            } else if (permA == null && permB != null) {
                detail.userBOnly.add(createFieldComparisonItem(fieldName, null, permB, 'Target User Only'));
            } else if (permA != null && permB != null) {
                if (fieldPermissionsEqual(permA, permB)) {
                    detail.common.add(createFieldComparisonItem(fieldName, permA, permB, 'Common'));
                } else {
                    detail.different.add(createFieldComparisonItem(fieldName, permA, permB, 'Different'));
                }
            }
        }
        
        return detail;
    }
    
    /**
     * Create comparison item for field permissions
     */
    private static PermissionWrappers.ComparisonItem createFieldComparisonItem(
        String fieldName,
        PermissionWrappers.FieldPermissionMeta permA,
        PermissionWrappers.FieldPermissionMeta permB,
        String status
    ) {
        PermissionWrappers.ComparisonItem item = new PermissionWrappers.ComparisonItem(fieldName, status);
        item.category = 'Field';
        item.userAValue = formatFieldPermissions(permA);
        item.userBValue = formatFieldPermissions(permB);
        
        if (permA != null) {
            item.details.put('userA', new Map<String, Boolean>{
                'Read' => permA.allowRead,
                'Edit' => permA.allowEdit
            });
        }
        if (permB != null) {
            item.details.put('userB', new Map<String, Boolean>{
                'Read' => permB.allowRead,
                'Edit' => permB.allowEdit
            });
        }
        
        return item;
    }
    
    /**
     * Format field permissions as string
     */
    private static String formatFieldPermissions(PermissionWrappers.FieldPermissionMeta perm) {
        if (perm == null) { return 'None'; }
        
        List<String> perms = new List<String>();
        if (perm.allowRead) { perms.add('Read'); }
        if (perm.allowEdit) { perms.add('Edit'); }
        
        return perms.isEmpty() ? 'None' : String.join(perms, ', ');
    }
    
    /**
     * Check if field permissions are equal
     */
    private static Boolean fieldPermissionsEqual(
        PermissionWrappers.FieldPermissionMeta permA,
        PermissionWrappers.FieldPermissionMeta permB
    ) {
        return permA.allowRead == permB.allowRead && permA.allowEdit == permB.allowEdit;
    }
    
    /**
     * Compare user/system permissions
     */
    private static PermissionWrappers.ComparisonDetail compareUserPermissions(
        Map<String, PermissionWrappers.UserPermissionMeta> userAPerms,
        Map<String, PermissionWrappers.UserPermissionMeta> userBPerms
    ) {
        PermissionWrappers.ComparisonDetail detail = new PermissionWrappers.ComparisonDetail();
        Set<String> allPerms = new Set<String>();
        allPerms.addAll(userAPerms.keySet());
        allPerms.addAll(userBPerms.keySet());
        
        for (String permName : allPerms) {
            PermissionWrappers.UserPermissionMeta permA = userAPerms.get(permName);
            PermissionWrappers.UserPermissionMeta permB = userBPerms.get(permName);
            
            Boolean hasA = (permA != null && permA.enabled);
            Boolean hasB = (permB != null && permB.enabled);
            
            if (hasA && !hasB) {
                detail.userAOnly.add(createSimpleItem(permName, 'Enabled', 'Disabled', 'Source User Only', 'User Permission'));
            } else if (!hasA && hasB) {
                detail.userBOnly.add(createSimpleItem(permName, 'Disabled', 'Enabled', 'Target User Only', 'User Permission'));
            } else if (hasA && hasB) {
                detail.common.add(createSimpleItem(permName, 'Enabled', 'Enabled', 'Common', 'User Permission'));
            }
        }
        
        return detail;
    }
    
    /**
     * Compare system permissions (boolean map)
     */
    private static PermissionWrappers.ComparisonDetail compareSystemPermissions(
        Map<String, Boolean> userAPerms,
        Map<String, Boolean> userBPerms
    ) {
        PermissionWrappers.ComparisonDetail detail = new PermissionWrappers.ComparisonDetail();
        Set<String> allPerms = new Set<String>();
        allPerms.addAll(userAPerms.keySet());
        allPerms.addAll(userBPerms.keySet());
        
        for (String permName : allPerms) {
            Boolean hasA = userAPerms.get(permName) == true;
            Boolean hasB = userBPerms.get(permName) == true;
            
            if (hasA && !hasB) {
                detail.userAOnly.add(createSimpleItem(permName, 'Enabled', 'Disabled', 'Source User Only', 'System'));
            } else if (!hasA && hasB) {
                detail.userBOnly.add(createSimpleItem(permName, 'Disabled', 'Enabled', 'Target User Only', 'System'));
            } else if (hasA && hasB) {
                detail.common.add(createSimpleItem(permName, 'Enabled', 'Enabled', 'Common', 'System'));
            }
        }
        
        return detail;
    }
    
    /**
     * Compare Apex class access
     */
    private static PermissionWrappers.ComparisonDetail compareApexAccess(
        Map<String, PermissionWrappers.ApexAccessMeta> userAApex,
        Map<String, PermissionWrappers.ApexAccessMeta> userBApex
    ) {
        PermissionWrappers.ComparisonDetail detail = new PermissionWrappers.ComparisonDetail();
        Set<String> allClasses = new Set<String>();
        allClasses.addAll(userAApex.keySet());
        allClasses.addAll(userBApex.keySet());
        
        for (String className : allClasses) {
            PermissionWrappers.ApexAccessMeta accessA = userAApex.get(className);
            PermissionWrappers.ApexAccessMeta accessB = userBApex.get(className);
            
            Boolean hasA = (accessA != null && accessA.enabled);
            Boolean hasB = (accessB != null && accessB.enabled);
            
            if (hasA && !hasB) {
                detail.userAOnly.add(createSimpleItem(className, 'Enabled', 'Disabled', 'Source User Only', 'Apex'));
            } else if (!hasA && hasB) {
                detail.userBOnly.add(createSimpleItem(className, 'Disabled', 'Enabled', 'Target User Only', 'Apex'));
            } else if (hasA && hasB) {
                detail.common.add(createSimpleItem(className, 'Enabled', 'Enabled', 'Common', 'Apex'));
            }
        }
        
        return detail;
    }
    
    /**
     * Compare tab visibility
     */
    private static PermissionWrappers.ComparisonDetail compareTabs(
        Map<String, PermissionWrappers.TabVisibilityMeta> userATabs,
        Map<String, PermissionWrappers.TabVisibilityMeta> userBTabs
    ) {
        PermissionWrappers.ComparisonDetail detail = new PermissionWrappers.ComparisonDetail();
        Set<String> allTabs = new Set<String>();
        allTabs.addAll(userATabs.keySet());
        allTabs.addAll(userBTabs.keySet());
        
        for (String tabName : allTabs) {
            PermissionWrappers.TabVisibilityMeta tabA = userATabs.get(tabName);
            PermissionWrappers.TabVisibilityMeta tabB = userBTabs.get(tabName);
            
            String visA = tabA != null ? tabA.visibility : 'None';
            String visB = tabB != null ? tabB.visibility : 'None';
            
            if (tabA != null && tabB == null) {
                detail.userAOnly.add(createSimpleItem(tabName, visA, 'None', 'Source User Only', 'Tab'));
            } else if (tabA == null && tabB != null) {
                detail.userBOnly.add(createSimpleItem(tabName, 'None', visB, 'Target User Only', 'Tab'));
            } else if (tabA != null && tabB != null) {
                if (visA == visB) {
                    detail.common.add(createSimpleItem(tabName, visA, visB, 'Common', 'Tab'));
                } else {
                    detail.different.add(createSimpleItem(tabName, visA, visB, 'Different', 'Tab'));
                }
            }
        }
        
        return detail;
    }
    
    /**
     * Compare record type access
     */
    private static PermissionWrappers.ComparisonDetail compareRecordTypes(
        Map<String, PermissionWrappers.RecordTypeMeta> userARTs,
        Map<String, PermissionWrappers.RecordTypeMeta> userBRTs
    ) {
        PermissionWrappers.ComparisonDetail detail = new PermissionWrappers.ComparisonDetail();
        Set<String> allRTs = new Set<String>();
        allRTs.addAll(userARTs.keySet());
        allRTs.addAll(userBRTs.keySet());
        
        for (String rtName : allRTs) {
            PermissionWrappers.RecordTypeMeta rtA = userARTs.get(rtName);
            PermissionWrappers.RecordTypeMeta rtB = userBRTs.get(rtName);
            
            Boolean visibleA = (rtA != null && rtA.visible);
            Boolean visibleB = (rtB != null && rtB.visible);
            
            String valueA = formatRecordType(rtA);
            String valueB = formatRecordType(rtB);
            
            if (visibleA && !visibleB) {
                detail.userAOnly.add(createSimpleItem(rtName, valueA, valueB, 'Source User Only', 'Record Type'));
            } else if (!visibleA && visibleB) {
                detail.userBOnly.add(createSimpleItem(rtName, valueA, valueB, 'Target User Only', 'Record Type'));
            } else if (visibleA && visibleB) {
                if (rtA.isDefault == rtB.isDefault) {
                    detail.common.add(createSimpleItem(rtName, valueA, valueB, 'Common', 'Record Type'));
                } else {
                    detail.different.add(createSimpleItem(rtName, valueA, valueB, 'Different', 'Record Type'));
                }
            }
        }
        
        return detail;
    }
    
    /**
     * Format record type info
     */
    private static String formatRecordType(PermissionWrappers.RecordTypeMeta rt) {
        if (rt == null || !rt.visible) { return 'Not Visible'; }
        return rt.isDefault ? 'Visible (Default)' : 'Visible';
    }
    
    /**
     * Create simple comparison item
     */
    private static PermissionWrappers.ComparisonItem createSimpleItem(
        String name,
        String valueA,
        String valueB,
        String status,
        String category
    ) {
        PermissionWrappers.ComparisonItem item = new PermissionWrappers.ComparisonItem(name, status);
        item.category = category;
        item.userAValue = valueA;
        item.userBValue = valueB;
        return item;
    }
}