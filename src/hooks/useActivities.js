import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  applyToActivity,
  cancelOwnApplication,
  createActivity,
  decideApplications,
  deleteActivity,
  getActivity,
  getActivityMaybe,
  getActivityPushStatus,
  getMyApplication,
  listActivities,
  listApplicantCounts,
  listApplications,
  listMyApplications,
  sendActivityPush,
  updateActivity,
} from "../lib/activityApi";

export function useActivities(kind) {
  return useQuery({
    queryKey: ["activities", kind],
    queryFn: () => listActivities(kind),
    staleTime: 2 * 60 * 1000,
  });
}

export function useApplicantCounts(kind, activityIds) {
  return useQuery({
    queryKey: ["applicant-counts", kind],
    queryFn: () => listApplicantCounts(kind, activityIds),
    staleTime: 30 * 1000,
    enabled: activityIds.length > 0,
  });
}

export function useActivity(kind, id) {
  return useQuery({
    queryKey: ["activity", kind, id],
    queryFn: () => getActivity(kind, id),
    staleTime: 5 * 60 * 1000,
  });
}

export function useActivityMaybe(kind, id) {
  return useQuery({
    queryKey: ["activity", kind, id],
    queryFn: () => getActivityMaybe(kind, id),
    staleTime: 5 * 60 * 1000,
  });
}

export function useMyApplication(kind, activityId, userId) {
  return useQuery({
    queryKey: ["application", kind, activityId, userId],
    queryFn: () => getMyApplication(kind, activityId, userId),
    staleTime: 30 * 1000,
    enabled: !!userId,
  });
}

export function useMyApplications(userId, { includeAdminMemos = false } = {}) {
  return useQuery({
    queryKey: ["my-applications", userId, { includeAdminMemos }],
    queryFn: () => listMyApplications(userId, { includeAdminMemos }),
    staleTime: 30 * 1000,
  });
}

export function useActivityApplications(kind, activityId) {
  return useQuery({
    queryKey: ["applications", kind, activityId],
    queryFn: () => listApplications(kind, activityId),
    staleTime: 30 * 1000,
  });
}

export function useApplyActivity(kind) {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ activityId, userId, existingApp, applicationNote }) =>
      applyToActivity(kind, activityId, userId, existingApp, applicationNote),
    onSuccess: (_data, variables) => {
      queryClient.invalidateQueries({
        queryKey: ["application", kind, variables.activityId, variables.userId],
      });
      queryClient.invalidateQueries({
        queryKey: ["my-applications", variables.userId],
      });
      queryClient.invalidateQueries({ queryKey: ["activities", kind] });
      queryClient.invalidateQueries({ queryKey: ["activity", kind, variables.activityId] });
      queryClient.invalidateQueries({ queryKey: ["applications", kind, variables.activityId] });
    },
  });
}

export function useCancelApplication(kind) {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ appId }) => cancelOwnApplication(kind, appId),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["application", kind] });
      queryClient.invalidateQueries({ queryKey: ["my-applications"] });
      queryClient.invalidateQueries({ queryKey: ["activities", kind] });
      queryClient.invalidateQueries({ queryKey: ["applications", kind] });
      queryClient.invalidateQueries({ queryKey: ["activity", kind] });
    },
  });
}

export function useDecideApplications(kind) {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ appIds, status }) =>
      decideApplications(kind, appIds, status),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["applications", kind] });
      queryClient.invalidateQueries({ queryKey: ["activity", kind] });
      queryClient.invalidateQueries({ queryKey: ["application", kind] });
      queryClient.invalidateQueries({ queryKey: ["my-applications"] });
      queryClient.invalidateQueries({ queryKey: ["activities", kind] });
    },
  });
}

export function useCreateActivity(kind) {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (payload) => createActivity(kind, payload),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["activities", kind] });
    },
  });
}

export function useUpdateActivity(kind) {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ id, payload }) => updateActivity(kind, id, payload),
    onSuccess: (_data, variables) => {
      queryClient.invalidateQueries({ queryKey: ["activities", kind] });
      queryClient.invalidateQueries({ queryKey: ["activity", kind, variables.id] });
    },
  });
}

export function useDeleteActivity(kind) {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id) => deleteActivity(kind, id),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["activities", kind] });
    },
  });
}

export function useActivityPushStatus(kind, activityId) {
  return useQuery({
    queryKey: ["activity-push-status", kind, activityId],
    queryFn: () => getActivityPushStatus(kind, activityId),
    staleTime: 0,
    gcTime: 0,
  });
}

export function useSendActivityPush(kind, activityId) {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ audience, message }) =>
      sendActivityPush(kind, activityId, audience, message),
    onSettled: () => {
      queryClient.invalidateQueries({
        queryKey: ["activity-push-status", kind, activityId],
      });
    },
  });
}
