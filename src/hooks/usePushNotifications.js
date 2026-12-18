import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { supabase } from '../lib/supabase'
import {
  deleteCurrentPushSubscription,
  getCurrentPushSubscription,
  getNotificationPermission,
  getPushSupportError,
  registerPushSubscription,
  saveCurrentPushSubscription,
} from '../lib/pushNotifications'

export function usePushNotifications(userId) {
  const queryClient = useQueryClient()
  const supportError = getPushSupportError()

  const query = useQuery({
    queryKey: ['push-subscription', userId],
    queryFn: async () => {
      if (supportError) {
        return {
          enabled: false,
          permission: getNotificationPermission(),
          supportError,
        }
      }

      const subscription = await getCurrentPushSubscription()
      if (!subscription) {
        return {
          enabled: false,
          permission: getNotificationPermission(),
          supportError: null,
        }
      }

      const { data, error } = await supabase
        .from('device_tokens')
        .select('id')
        .eq('user_id', userId)
        .eq('endpoint', subscription.endpoint)
        .maybeSingle()

      if (error) throw error

      // 브라우저에는 구독이 살아 있는데 서버 기록만 없으면(만료 처리, 구독 갱신 등)
      // 다시 등록해서 알림이 조용히 끊기지 않게 한다.
      const permission = getNotificationPermission()
      if (!data && permission === 'granted') {
        await registerPushSubscription(subscription)
        return { enabled: true, permission, supportError: null }
      }

      return {
        enabled: !!data,
        permission,
        supportError: null,
      }
    },
    enabled: !!userId,
    staleTime: 30 * 1000,
  })

  const enable = useMutation({
    mutationFn: () => saveCurrentPushSubscription(),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['push-subscription', userId] })
    },
  })

  const disable = useMutation({
    mutationFn: () => deleteCurrentPushSubscription(userId),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['push-subscription', userId] })
    },
  })

  return {
    ...query,
    enable,
    disable,
    supportError,
  }
}
