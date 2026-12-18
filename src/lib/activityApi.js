import { supabase } from './supabase'
import { parseImagePaths, removeImages } from './storageApi'

export const activityConfigs = {
  volunteer: {
    table: 'volunteer_activities',
    applicationTable: 'volunteer_applications',
    foreignKey: 'volunteer_activity_id',
    userRelation: 'volunteer_applications_user_id_fkey',
    cancelRpc: 'cancel_own_volunteer_application',
    decideRpc: 'decide_volunteer_application',
    adminMemoForeignKey: 'volunteer_application_id',
    listPath: '/volunteer',
    adminEditPath: '/admin/volunteer',
    adminApplicationsPath: '/admin/volunteer',
    label: '봉사활동',
  },
  education: {
    table: 'educations',
    applicationTable: 'education_applications',
    foreignKey: 'education_id',
    userRelation: 'education_applications_user_id_fkey',
    cancelRpc: 'cancel_own_education_application',
    decideRpc: 'decide_education_application',
    adminMemoForeignKey: 'education_application_id',
    listPath: '/education',
    adminEditPath: '/admin/education',
    adminApplicationsPath: '/admin/education',
    label: '교육',
  },
}

const tableToKind = {
  volunteer_activities: 'volunteer',
  educations: 'education',
}

function throwIfError(error) {
  if (error) {
    throw error
  }
}

async function fetchActivity(kind, id, { maybe = false } = {}) {
  const cfg = getActivityConfig(kind)
  const query = supabase
    .from(cfg.table)
    .select('*')
    .eq('id', id)

  const { data, error } = maybe ? await query.maybeSingle() : await query.single()
  throwIfError(error)

  return data
}

export function getActivityKind(table) {
  const kind = tableToKind[table]
  if (!kind) {
    throw new Error(`Unsupported activity table: ${table}`)
  }
  return kind
}

export function getActivityConfig(kind) {
  const config = activityConfigs[kind]
  if (!config) {
    throw new Error(`Unsupported activity kind: ${kind}`)
  }
  return config
}

export async function listActivities(kind) {
  const cfg = getActivityConfig(kind)
  const { data, error } = await supabase
    .from(cfg.table)
    .select('*')
    .order('created_at', { ascending: false })

  throwIfError(error)

  return (data ?? []).filter(Boolean)
}

export async function listApplicantCounts(kind, activityIds) {
  if (activityIds.length === 0) {
    return {}
  }

  const cfg = getActivityConfig(kind)
  const { data, error } = await supabase
    .from(cfg.applicationTable)
    .select(cfg.foreignKey)
    .in(cfg.foreignKey, activityIds)
    .neq('status', 'cancelled')
    .neq('status', 'rejected')

  throwIfError(error)

  const counts = {}
  for (const row of data ?? []) {
    counts[row[cfg.foreignKey]] = (counts[row[cfg.foreignKey]] ?? 0) + 1
  }
  return counts
}

export async function getActivity(kind, id) {
  return fetchActivity(kind, id)
}

export async function getActivityMaybe(kind, id) {
  return fetchActivity(kind, id, { maybe: true })
}

export async function createActivity(kind, payload) {
  const cfg = getActivityConfig(kind)
  const { error } = await supabase.from(cfg.table).insert(payload)

  throwIfError(error)
}

export async function updateActivity(kind, id, payload) {
  const cfg = getActivityConfig(kind)
  const { error } = await supabase.from(cfg.table).update(payload).eq('id', id)

  throwIfError(error)
}

export async function deleteActivity(kind, id) {
  const cfg = getActivityConfig(kind)
  const activity = await getActivity(kind, id)
  const imagePaths = parseImagePaths(activity.image_path)

  await removeImages(kind, imagePaths)

  const { error } = await supabase.from(cfg.table).delete().eq('id', id)

  throwIfError(error)
}

export async function getMyApplication(kind, activityId, userId) {
  const cfg = getActivityConfig(kind)
  const { data, error } = await supabase
    .from(cfg.applicationTable)
    .select('*')
    .eq(cfg.foreignKey, activityId)
    .eq('user_id', userId)
    .maybeSingle()

  throwIfError(error)

  return data
}

export async function applyToActivity(kind, activityId, userId, existingApplication, applicationNote) {
  const cfg = getActivityConfig(kind)
  const note = applicationNote?.trim() || null

  if (existingApplication?.status === 'cancelled') {
    const { data, error } = await supabase
      .from(cfg.applicationTable)
      .update({
        status: 'pending',
        cancelled_at: null,
        cancelled_by: null,
        decided_at: null,
        decided_by: null,
        application_note: note,
      })
      .eq('id', existingApplication.id)
      .select('*')
      .single()

    throwIfError(error)

    return data
  }

  const { data, error } = await supabase
    .from(cfg.applicationTable)
    .insert({
      [cfg.foreignKey]: activityId,
      user_id: userId,
      status: 'pending',
      application_note: note,
    })
    .select('*')
    .single()

  throwIfError(error)

  return data
}

export async function cancelOwnApplication(kind, applicationId) {
  const cfg = getActivityConfig(kind)
  const { error } = await supabase.rpc(cfg.cancelRpc, {
    application_id: applicationId,
  })

  throwIfError(error)
}

export async function listApplications(kind, activityId) {
  const cfg = getActivityConfig(kind)
  const { data, error } = await supabase
    .from(cfg.applicationTable)
    .select(`*, users!${cfg.userRelation}(id, name, english_name, role, member_number, phone, email, workplace_or_school, volunteer_experience, education_experience)`)
    .eq(cfg.foreignKey, activityId)
    .order('created_at', { ascending: false })

  throwIfError(error)

  const applications = data ?? []
  const applicationIds = applications.map((application) => application.id)

  if (applicationIds.length === 0) {
    return applications
  }

  const { data: adminMemos, error: adminMemosError } = await supabase
    .from('application_admin_memos')
    .select(`${cfg.adminMemoForeignKey}, memo`)
    .in(cfg.adminMemoForeignKey, applicationIds)

  throwIfError(adminMemosError)

  const memoByApplicationId = new Map(
    (adminMemos ?? []).map((row) => [row[cfg.adminMemoForeignKey], row.memo])
  )

  return applications.map((application) => ({
    ...application,
    admin_memo: memoByApplicationId.get(application.id) ?? null,
  }))
}

export async function saveApplicationAdminMemo(kind, applicationId, memoText) {
  const cfg = getActivityConfig(kind)

  if (!memoText.trim()) {
    const { error } = await supabase
      .from('application_admin_memos')
      .delete()
      .eq(cfg.adminMemoForeignKey, applicationId)

    throwIfError(error)
    return null
  }

  const { data, error } = await supabase
    .from('application_admin_memos')
    .upsert(
      {
        [cfg.adminMemoForeignKey]: applicationId,
        memo: memoText,
      },
      { onConflict: cfg.adminMemoForeignKey }
    )
    .select('memo')
    .single()

  throwIfError(error)
  return data.memo
}

export async function listMyApplications(userId, { includeAdminMemos = false } = {}) {
  const kinds = ['volunteer', 'education']
  const results = []

  for (const kind of kinds) {
    const cfg = getActivityConfig(kind)
    const { data, error } = await supabase
      .from(cfg.applicationTable)
      .select(`*, ${cfg.table}!inner(id, title, starts_at, ends_at, location)`)
      .eq('user_id', userId)
      .order('created_at', { ascending: false })

    throwIfError(error)

    const applications = (data ?? []).filter(Boolean)
    let adminMemoByApplicationId = new Map()

    if (includeAdminMemos && applications.length > 0) {
      const { data: adminMemos, error: adminMemosError } = await supabase
        .from('application_admin_memos')
        .select(`${cfg.adminMemoForeignKey}, memo`)
        .in(cfg.adminMemoForeignKey, applications.map((application) => application.id))

      throwIfError(adminMemosError)
      adminMemoByApplicationId = new Map(
        (adminMemos ?? []).map((row) => [row[cfg.adminMemoForeignKey], row.memo])
      )
    }

    for (const app of applications) {
      if (!app.status || !app[cfg.table]) {
        continue
      }

      results.push({
        ...app,
        kind,
        _activity: app[cfg.table],
        detailPath: kind === 'volunteer' ? '/volunteer' : '/education',
        ...(includeAdminMemos
          ? { admin_memo: adminMemoByApplicationId.get(app.id) ?? null }
          : {}),
      })
    }
  }

  results.sort((a, b) => new Date(b.created_at) - new Date(a.created_at))
  return results
}

export async function decideApplications(kind, applicationIds, nextStatus) {
  const cfg = getActivityConfig(kind)

  for (const applicationId of applicationIds) {
    const { error } = await supabase.rpc(cfg.decideRpc, {
      application_id: applicationId,
      next_status: nextStatus,
    })

    throwIfError(error)
  }
}

export async function getActivityPushStatus(kind, activityId) {
  const { data, error } = await supabase.rpc('get_activity_push_status', {
    p_kind: kind,
    p_activity_id: activityId,
  })
  throwIfError(error)

  return data
}

export async function sendActivityPush(kind, activityId, audience, message) {
  const { data, error } = await supabase.rpc('send_activity_push', {
    p_kind: kind,
    p_activity_id: activityId,
    p_audience: audience,
    p_message: message,
  })
  throwIfError(error)

  return data
}
